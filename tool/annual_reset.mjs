import { initializeApp, cert } from 'firebase-admin/app';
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
  console.error(
    '[ERROR] FIREBASE_SERVICE_ACCOUNT_JSON bukan JSON valid:',
    err.message
  );
  process.exit(1);
}

initializeApp({
  credential: cert(serviceAccount),
});

const db = getFirestore();

async function deleteCollectionAll(collectionName, batchSize = 400) {
  if (isDryRun) {
    const totalSnap = await db.collection(collectionName).count().get();
    return totalSnap.data().count;
  }

  let deleted = 0;
  while (true) {
    const snap = await db.collection(collectionName).limit(batchSize).get();
    if (snap.empty) break;

    const batch = db.batch();
    for (const doc of snap.docs) {
      batch.delete(doc.ref);
    }
    await batch.commit();
    deleted += snap.size;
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
    `[AnnualReset] Memulai reset tahunan (REPORTS ONLY - ${isDryRun ? 'DRY RUN' : 'LIVE'})...`
  );

  // Hanya menghapus koleksi bully_reports; sekolah, akun, SOS, dan log tetap dipertahankan
  const deletedReports = await deleteCollectionAll('bully_reports');

  const summary = {
    lastResetYear: getCurrentWibYear(),
    lastResetBy: 'GitHub Actions (Otomatis)',
    scope: 'reports_only',
    deletedReports,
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
