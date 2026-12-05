import 'dart:ui';
import 'package:flutter/material.dart';

class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blurSigma;
  final double? height;
  final double? width;
  final Color? tintColor;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding,
    this.margin,
    this.blurSigma = 22,
    this.height,
    this.width,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseTint =
        tintColor ?? (isDark ? const Color(0xFF09090B) : Colors.white);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? const Color(0x55000000)
                : const Color(0x160F172A),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          const BoxShadow(
            color: Color(0x0A0A84FF),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: CustomPaint(
            painter: LiquidCardDropletPainter(
              borderRadius: borderRadius,
              isDark: isDark,
            ),
            child: Container(
              height: height,
              width: width,
              padding: padding,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: const [0.0, 0.45, 1.0],
                  colors: isDark && tintColor == null
                      ? [
                          baseTint.withValues(alpha: 0.80),
                          baseTint.withValues(alpha: 0.66),
                          baseTint.withValues(alpha: 0.56),
                        ]
                      : [
                          baseTint.withValues(alpha: 0.58),
                          baseTint.withValues(alpha: 0.36),
                          baseTint.withValues(alpha: 0.24),
                        ],
                ),
                borderRadius: BorderRadius.circular(borderRadius),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class LiquidCardDropletPainter extends CustomPainter {
  final double borderRadius;
  final bool isDark;

  const LiquidCardDropletPainter({
    required this.borderRadius,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));

    canvas.save();
    canvas.clipRRect(rrect);

    // Subtle 3D top specular dome + bottom cool caustic depth
    final domePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.10),
                Colors.transparent,
                const Color(0xFF38BDF8).withValues(alpha: 0.06),
              ]
            : [
                Colors.white.withValues(alpha: 0.45),
                Colors.transparent,
                const Color(0xFFBAE6FD).withValues(alpha: 0.16),
              ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, domePaint);

    // Sculpted 3D inner bevel rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.22 : 0.94),
          const Color(0xFF7DD3FC).withValues(alpha: isDark ? 0.12 : 0.32),
          Colors.white.withValues(alpha: isDark ? 0.08 : 0.50),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(0.7), rimPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(LiquidCardDropletPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.isDark != isDark;
  }
}

class LiquidGlassBackdrop extends StatelessWidget {
  final Widget child;

  const LiquidGlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF000000),
                  Color(0xFF000000),
                  Color(0xFF020305),
                ]
              : const [
                  Color(0xFFEAF2FF),
                  Color(0xFFF6F8FC),
                  Color(0xFFFFF7EA),
                ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            left: -60,
            child: _AmbientOrb(
              size: 280,
              color: const Color(0xFF0A84FF)
                  .withValues(alpha: isDark ? 0.07 : 0.18),
            ),
          ),
          Positioned(
            top: 220,
            right: -80,
            child: _AmbientOrb(
              size: 250,
              color: (isDark ? const Color(0xFF5E5CE6) : const Color(0xFFF59E0B))
                  .withValues(alpha: isDark ? 0.05 : 0.15),
            ),
          ),
          Positioned(
            bottom: -70,
            left: 20,
            child: _AmbientOrb(
              size: 260,
              color: const Color(0xFF64D2FF)
                  .withValues(alpha: isDark ? 0.05 : 0.16),
            ),
          ),
          Align(
            alignment: const Alignment(0.15, 0.1),
            child: _AmbientOrb(
              size: 360,
              color: const Color(0xFF38BDF8)
                  .withValues(alpha: isDark ? 0.04 : 0.11),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _AmbientOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _AmbientOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class LiquidGlassEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;

  const LiquidGlassEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 380),
  });

  @override
  State<LiquidGlassEntrance> createState() => _LiquidGlassEntranceState();
}

class _LiquidGlassEntranceState extends State<LiquidGlassEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(curve);

    final delayMs = (widget.index.clamp(0, 6)) * 45;
    if (delayMs == 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

class LiquidGlassPulseDot extends StatefulWidget {
  final Color color;
  final double size;

  const LiquidGlassPulseDot({
    super.key,
    required this.color,
    this.size = 9,
  });

  @override
  State<LiquidGlassPulseDot> createState() => _LiquidGlassPulseDotState();
}

class _LiquidGlassPulseDotState extends State<LiquidGlassPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final scale = 0.85 + (_controller.value * 0.35);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 * _controller.value),
                blurRadius: 6 * scale,
                spreadRadius: 2 * _controller.value,
              ),
            ],
          ),
        );
      },
    );
  }
}

class LiquidGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool centerTitle;
  final double? titleSpacing;

  const LiquidGlassAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.centerTitle = false,
    this.titleSpacing,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      centerTitle: centerTitle,
      titleSpacing: titleSpacing,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF070709).withValues(alpha: 0.82),
                        const Color(0xFF030305).withValues(alpha: 0.65),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.66),
                        Colors.white.withValues(alpha: 0.40),
                      ],
              ),
              border: Border(
                bottom: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : Colors.white.withValues(alpha: 0.90),
                  width: 1.1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LiquidGlassShaderBar extends StatefulWidget {
  final Widget child;
  final double height;
  final double borderRadius;
  final Rect pillRect;
  final bool isDragging;

  const LiquidGlassShaderBar({
    super.key,
    required this.child,
    required this.height,
    required this.borderRadius,
    required this.pillRect,
    this.isDragging = false,
  });

  @override
  State<LiquidGlassShaderBar> createState() => _LiquidGlassShaderBarState();
}

class _LiquidGlassShaderBarState extends State<LiquidGlassShaderBar> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? const Color(0x66000000)
                : const Color(0x1D0F172A),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
          const BoxShadow(
            color: Color(0x0D0A84FF),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: CustomPaint(
          painter: _WebLiquidGlassPainter(
            pillRect: widget.pillRect,
            borderRadius: widget.borderRadius,
            isDragging: widget.isDragging,
            isDark: isDark,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF141418).withValues(alpha: 0.80),
                        const Color(0xFF0A0A0E).withValues(alpha: 0.64),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.80),
                        const Color(0xFFF1F5F9).withValues(alpha: 0.64),
                      ],
              ),
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _WebLiquidGlassPainter extends CustomPainter {
  final Rect pillRect;
  final double borderRadius;
  final bool isDragging;
  final bool isDark;

  const _WebLiquidGlassPainter({
    required this.pillRect,
    required this.borderRadius,
    required this.isDragging,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outerRRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(borderRadius),
    );

    // 3D iOS sculpted glass dock bevel (crisp top highlight + soft inner bottom depth)
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.16 : 0.72),
          Colors.white.withValues(alpha: 0.0),
          Colors.black.withValues(alpha: isDark ? 0.22 : 0.05),
        ],
        stops: const [0.0, 0.28, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(outerRRect, sheenPaint);

    // Subtle 3D glass rim highlight (top brighter than bottom)
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.24 : 0.92),
          Colors.white.withValues(alpha: isDark ? 0.06 : 0.30),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(outerRRect.deflate(0.6), rimPaint);
  }

  @override
  bool shouldRepaint(_WebLiquidGlassPainter oldDelegate) {
    return oldDelegate.pillRect != pillRect ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.isDark != isDark;
  }
}
