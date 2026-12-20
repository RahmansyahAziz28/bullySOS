import { initializeApp, cert } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';

const rawServiceAccount = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
const isDryRun = String(process.env.DRY_RUN || '').toLowerCase() === 'true';

if (!rawServiceAccount || !rawServiceAccount.trim()) {
  console.error(
    '[ERROR] Environment variable FIREBASE_SERVICE_ACCOUNT_JSON belum diisi.'
  );
  process.exit(1);
}

let serviceAccount;
try {
  serviceAccount = JSON.parse(rawServiceAccount);
} catch (err) {
  console.error('[ERROR] FIREBASE_SERVICE_ACCOUNT_JSON bukan JSON valid:', err.message);
  process.exit(1);
}

initializeApp({
  credential: cert(serviceAccount),
});

const db = getFirestore();
const auth = getAuth();

async function deleteCollectionAll(collectionName, batchSize = 400) {
  let deleted = 0;
  while (true) {
    const snap = await db.collection(collectionName).limit(batchSize).get();
    if (snap.empty) break;

    if (isDryRun) {
      const totalSnap = await db.collection(collectionName).count().get();
      return totalSnap.data().count;
    }

    const batch = db.batch();
    for (const doc of snap.docs) {
      batch.delete(doc.ref);
    }
    await batch.commit();
    deleted += snap.size;
  }
  return deleted;
}

async function deleteNonSuperAdminUsersFirestore(superAdminUids) {
  const snap = await db.collection('users').get();
  const toDelete = snap.docs.filter((doc) => !superAdminUids.has(doc.id));

  if (isDryRun) {
    return toDelete.length;
  }

  let deleted = 0;
  const chunkSize = 400;
  for (let i = 0; i < toDelete.length; i += chunkSize) {
    const chunk = toDelete.slice(i, i + chunkSize);
    const batch = db.batch();
    for (const doc of chunk) {
      batch.delete(doc.ref);
    }
    await batch.commit();
    deleted += chunk.length;
  }
  return deleted;
}

async function deleteNonSuperAdminAuthUsers(superAdminUids) {
  const uidsToDelete = [];
  let nextPageToken;

  do {
    const result = await auth.listUsers(1000, nextPageToken);
    for (const userRecord of result.users) {
      if (!superAdminUids.has(userRecord.uid)) {
        uidsToDelete.push(userRecord.uid);
      }
    }
    nextPageToken = result.pageToken;
  } while (nextPageToken);

  if (isDryRun) {
    return uidsToDelete.length;
  }

  let deleted = 0;
  const chunkSize = 1000;
  for (let i = 0; i < uidsToDelete.length; i += chunkSize) {
    const chunk = uidsToDelete.slice(i, i + chunkSize);
    const res = await auth.deleteUsers(chunk);
    deleted += res.successCount;
    if (res.failureCount > 0) {
      console.warn(
        `[WARN] Gagal menghapus ${res.failureCount} akun Auth:`,
        res.errors.map((e) => e.error.message)
      );
    }
  }
  return deleted;
}

function getCurrentWibYear() {
  const formatted = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
  }).format(new Date());
  return Number.parseInt(formatted, 10);
}

async function main() {
  console.log(
    `[AnnualReset] Memulai proses reset tahunan (${isDryRun ? 'DRY RUN' : 'LIVE'})...`
  );

  // 1. Identifikasi semua akun Super Admin yang WAJIB dipertahankan
  const superAdminSnap = await db
    .collection('users')
    .where('role', '==', 'super_admin')
    .get();

  const superAdminUids = new Set(superAdminSnap.docs.map((doc) => doc.id));
  const superAdminEmails = superAdminSnap.docs.map(
    (doc) => doc.data()?.email || doc.id
  );

  if (superAdminUids.size === 0) {
    console.error(
      '[ABORT] Tidak ditemukan akun dengan role == "super_admin" di Firestore. Proses dibatalkan demi keamanan.'
    );
    process.exit(1);
  }

  console.log(
    `[AnnualReset] Ditemukan ${superAdminUids.size} akun Super Admin yang akan dipertahankan:`,
    superAdminEmails.join(', ')
  );

  // 2. Hapus semua data koleksi selain super_admin
  const deletedSos = await deleteCollectionAll('sos_sessions');
  const deletedReports = await deleteCollectionAll('bully_reports');
  const deletedLogs = await deleteCollectionAll('verification_logs');
  const deletedSchools = await deleteCollectionAll('schools');
  const deletedUsers = await deleteNonSuperAdminUsersFirestore(superAdminUids);
  const deletedAuthUsers = await deleteNonSuperAdminAuthUsers(superAdminUids);

  const summary = {
    lastResetYear: getCurrentWibYear(),
    lastResetBy: 'GitHub Actions (Otomatis)',
    deletedSos,
    deletedReports,
    deletedLogs,
    deletedSchools,
    deletedUsers,
    deletedAuthUsers,
    preservedSuperAdmins: superAdminUids.size,
  };

  if (!isDryRun) {
    await db.collection('system').doc('maintenance').set(
      {
        ...summary,
        lastResetAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  console.log('[AnnualReset] Selesai:', JSON.stringify(summary, null, 2));
}

main().catch((err) => {
  console.error('[ERROR] Annual reset gagal:', err);
  process.exit(1);
});
