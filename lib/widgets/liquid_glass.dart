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
          BoxShadow(
            color: const Color(0x0A0A84FF),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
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
                        baseTint.withValues(alpha: 0.82),
                        baseTint.withValues(alpha: 0.68),
                        baseTint.withValues(alpha: 0.58),
                      ]
                    : [
                        baseTint.withValues(alpha: 0.48),
                        baseTint.withValues(alpha: 0.30),
                        baseTint.withValues(alpha: 0.20),
                      ],
              ),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.92),
                width: 1.2,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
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
  static Future<FragmentProgram?>? _programFuture;
  FragmentProgram? _program;

  static Future<FragmentProgram?> _loadProgram() {
    _programFuture ??= FragmentProgram.fromAsset('shaders/liquid_glass_lens.frag')
        .then<FragmentProgram?>((p) => p)
        .catchError((_) => null);
    return _programFuture!;
  }

  @override
  void initState() {
    super.initState();
    if (ImageFilter.isShaderFilterSupported) {
      _loadProgram().then((program) {
        if (mounted && program != null) {
          setState(() => _program = program);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final usingShader = ImageFilter.isShaderFilterSupported && _program != null;
    ImageFilter filter;
    if (usingShader) {
      final shader = _program!.fragmentShader();
      // Indices 0..1 are uSize (auto-set by ImageFilter.shader)
      shader.setFloat(2, widget.pillRect.left);
      shader.setFloat(3, widget.pillRect.top);
      shader.setFloat(4, widget.pillRect.width);
      shader.setFloat(5, widget.pillRect.height);
      shader.setFloat(6, widget.borderRadius);
      shader.setFloat(7, widget.isDragging ? 1.0 : 0.0);
      shader.setFloat(8, isDark ? 1.0 : 0.0);
      filter = ImageFilter.shader(shader);
    } else {
      // Light blur keeps cards/text crisp and recognizable behind the glass,
      // matching the mobile GLSL lens shader's micro-softening.
      filter = ImageFilter.blur(sigmaX: 7, sigmaY: 7);
    }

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
        child: BackdropFilter(
          filter: filter,
          child: CustomPaint(
            painter: usingShader
                ? null
                : _WebLiquidGlassPainter(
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
                          const Color(0xFF09090B).withValues(alpha: 0.48),
                          const Color(0xFF040406).withValues(alpha: 0.30),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.16),
                          Colors.white.withValues(alpha: 0.06),
                        ],
                ),
                borderRadius: BorderRadius.circular(widget.borderRadius),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.white.withValues(alpha: 0.90),
                  width: 1.2,
                ),
              ),
              child: widget.child,
            ),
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

    // Top specular glass sheen across the dock (kept subtle so content stays clear)
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.10 : 0.18),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: isDark ? 0.04 : 0.08),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(outerRRect, sheenPaint);

    // Subtle chromatic edge rim (Web fallback for GLSL dispersion)
    final prismPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF64D2FF).withValues(alpha: isDark ? 0.22 : 0.42),
          Colors.white.withValues(alpha: isDark ? 0.18 : 0.72),
          const Color(0xFF0A84FF).withValues(alpha: isDark ? 0.20 : 0.35),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(outerRRect.deflate(0.8), prismPaint);

    // Active / dragging lens pill specular & chromatic rim
    final pillRRect = RRect.fromRectAndRadius(
      pillRect,
      Radius.circular(pillRect.height * 0.5),
    );
    final pillGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.9,
        colors: [
          Colors.white.withValues(
            alpha: isDark
                ? (isDragging ? 0.18 : 0.10)
                : (isDragging ? 0.55 : 0.35),
          ),
          Colors.transparent,
        ],
      ).createShader(pillRect);
    canvas.drawRRect(pillRRect, pillGlow);

    final pillRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isDragging ? 2.0 : 1.3
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.40 : 0.95),
          const Color(0xFF64D2FF).withValues(alpha: isDark ? 0.30 : 0.55),
          Colors.white.withValues(alpha: isDark ? 0.22 : 0.75),
        ],
      ).createShader(pillRect);
    canvas.drawRRect(pillRRect, pillRim);
  }

  @override
  bool shouldRepaint(_WebLiquidGlassPainter oldDelegate) {
    return oldDelegate.pillRect != pillRect ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.isDark != isDark;
  }
}
