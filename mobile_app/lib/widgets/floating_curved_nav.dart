import 'package:flutter/material.dart';

class FloatingNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const FloatingNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class FloatingCurvedNav extends StatelessWidget {
  const FloatingCurvedNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingNavItem> items;

  static const _primary = Color(0xFF2B5BB5);
  static const _muted = Color(0xFF64748B);
  static const _barHeight = 60.0;
  static const _circleSize = 44.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: SizedBox(
          height: _barHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const innerPad = 14.0;
              final width = constraints.maxWidth;
              final innerWidth = width - (innerPad * 2);
              final count = items.length;
              final itemWidth = innerWidth / count;

              return TweenAnimationBuilder<double>(
                tween: Tween<double>(end: currentIndex.toDouble()),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOutCubic,
                builder: (context, animatedIndex, _) {
                  final centerX = innerPad + (animatedIndex + 0.5) * itemWidth;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Floating pill background with smooth gliding concave curve
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _CurvedPillPainter(
                            notchCenterX: centerX,
                            cornerRadius: 24,
                          ),
                        ),
                      ),

                      // Gliding popped-up blue circle nestled inside the curve
                      Positioned(
                        left: centerX - (_circleSize / 2),
                        top: -12,
                        child: Container(
                          width: _circleSize,
                          height: _circleSize,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF3669C9), Color(0xFF234B96)],
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _primary.withValues(alpha: 0.30),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            switchInCurve: Curves.easeOut,
                            switchOutCurve: Curves.easeIn,
                            child: Icon(
                              items[currentIndex].activeIcon,
                              key: ValueKey<int>(currentIndex),
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                        ),
                      ),

                      // Interactive tab hit areas + labels + unselected icons
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: innerPad),
                          child: Row(
                            children: List.generate(count, (i) {
                              final item = items[i];
                              final selected = i == currentIndex;
                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onTap(i),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      AnimatedOpacity(
                                        duration: const Duration(milliseconds: 180),
                                        opacity: selected ? 0.0 : 1.0,
                                        child: Icon(
                                          item.icon,
                                          size: 21,
                                          color: _muted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      AnimatedDefaultTextStyle(
                                        duration: const Duration(milliseconds: 220),
                                        curve: Curves.easeInOut,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected ? _primary : _muted,
                                        ),
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CurvedPillPainter extends CustomPainter {
  _CurvedPillPainter({
    required this.notchCenterX,
    required this.cornerRadius,
  });

  final double notchCenterX;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius.clamp(0.0, h / 2);

    // Concave notch geometry centered smoothly on notchCenterX
    const notchHalfW = 33.0;
    const notchDepth = 29.0;
    final leftStart = (notchCenterX - notchHalfW).clamp(r, w - r);
    final rightEnd = (notchCenterX + notchHalfW).clamp(r, w - r);
    final midX = notchCenterX.clamp(leftStart + 8.0, rightEnd - 8.0);
    final leftSpan = midX - leftStart;
    final rightSpan = rightEnd - midX;

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(leftStart, 0)
      // Smooth curved dip down into the center
      ..cubicTo(
        leftStart + leftSpan * 0.42,
        0,
        midX - leftSpan * 0.56,
        notchDepth,
        midX,
        notchDepth,
      )
      // Smooth curved rise back up to the top edge
      ..cubicTo(
        midX + rightSpan * 0.56,
        notchDepth,
        rightEnd - rightSpan * 0.42,
        0,
        rightEnd,
        0,
      )
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();

    // Soft floating elevation shadow
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.11), 12, true);

    // Crisp white pill fill
    final fillPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Subtle hairline border
    final borderPaint = Paint()
      ..color = const Color(0xFFE6EDF5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CurvedPillPainter oldDelegate) {
    return oldDelegate.notchCenterX != notchCenterX ||
        oldDelegate.cornerRadius != cornerRadius;
  }
}
