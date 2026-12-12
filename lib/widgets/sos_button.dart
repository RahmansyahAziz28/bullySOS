import 'dart:async';

import 'package:material_ui/material_ui.dart';

class SosButton extends StatefulWidget {
  final bool isActive;
  final VoidCallback onDoubleTap;

  const SosButton({
    super.key,
    required this.isActive,
    required this.onDoubleTap,
  });

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton> with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  late final AnimationController _rippleController;
  late final Animation<double> _rippleScale;
  late final Animation<double> _rippleOpacity;

  bool _isPressed = false;
  int _tapCount = 0;
  Timer? _tapResetTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _rippleScale = Tween<double>(begin: 1.0, end: 1.38).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );
    _rippleOpacity = Tween<double>(begin: 0.5, end: 0.0).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );
  }

  @override
  void didUpdateWidget(SosButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isActive && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _tapResetTimer?.cancel();
    _pulseController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  void _handleTap() {
    _rippleController.forward(from: 0);
    _tapResetTimer?.cancel();

    setState(() => _tapCount += 1);

    if (_tapCount >= 2) {
      setState(() => _tapCount = 0);
      widget.onDoubleTap();
      return;
    }

    _tapResetTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _tapCount = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final baseColor =
        widget.isActive ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32);

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        _handleTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: SizedBox(
        width: 240,
        height: 240,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Tap ripple ring animation
            AnimatedBuilder(
              animation: _rippleController,
              builder: (_, _) {
                if (!_rippleController.isAnimating &&
                    _rippleController.value == 0) {
                  return const SizedBox.shrink();
                }
                return Transform.scale(
                  scale: _rippleScale.value,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: baseColor.withValues(alpha: _rippleOpacity.value),
                        width: 4,
                      ),
                    ),
                  ),
                );
              },
            ),
            // Main pulsing + tap-bounce button
            AnimatedScale(
              scale: _isPressed ? 0.92 : 1.0,
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              child: AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: widget.isActive ? _pulseAnimation.value : 1.0,
                    child: child,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: baseColor,
                    boxShadow: [
                      BoxShadow(
                        color: baseColor.withValues(
                            alpha: widget.isActive ? 0.5 : 0.35),
                        blurRadius: widget.isActive ? 32 : 16,
                        spreadRadius: widget.isActive ? 8 : 4,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.isActive
                            ? Icons.warning_rounded
                            : Icons.shield_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Text(
                          widget.isActive ? 'SOS\nACTIVE' : 'SAFE',
                          key: ValueKey(widget.isActive),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _tapCount == 1
                            ? 'Ketuk 1x lagi...'
                            : (widget.isActive
                                ? 'ketuk 2x untuk batal'
                                : 'ketuk 2x untuk SOS'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                          fontWeight: _tapCount == 1
                              ? FontWeight.w700
                              : FontWeight.normal,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
