import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A moving field of light behind a screen, drawn by a fragment shader. It
/// holds still when the phone asks for less motion, and falls back to a plain
/// gradient where the shader cannot load.
class Backdrop extends StatefulWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  /// Tests turn this off, since an endless animation never settles.
  static bool animate = true;

  @override
  State<Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<Backdrop>
    with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram?>? _program;

  late final time = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );
  ui.FragmentShader? shader;

  @override
  void initState() {
    super.initState();
    _program ??= ui.FragmentProgram.fromAsset('shaders/aurora.frag')
        .then<ui.FragmentProgram?>((program) => program)
        .catchError((Object _) => null);
    _program!.then((program) {
      if (mounted && program != null) {
        setState(() => shader = program.fragmentShader());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Backdrop.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!time.isAnimating) time.repeat();
    } else {
      time.stop();
    }
  }

  @override
  void dispose() {
    time.dispose();
    shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Light(shader, time, scheme.surface, scheme.primary),
        // Its own layer, so the moving light does not repaint the page.
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class _Light extends CustomPainter {
  _Light(this.shader, this.time, this.base, this.glow) : super(repaint: time);

  final ui.FragmentShader? shader;
  final Animation<double> time;
  final Color base;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final shader = this.shader;
    final paint = Paint();
    if (shader == null) {
      paint.shader = ui.Gradient.linear(area.topRight, area.center, [
        Color.lerp(base, glow, 0.14)!,
        base,
      ]);
    } else {
      final values = [
        size.width,
        size.height,
        time.value,
        base.r,
        base.g,
        base.b,
        glow.r,
        glow.g,
        glow.b,
      ];
      for (var i = 0; i < values.length; i++) {
        shader.setFloat(i, values[i]);
      }
      paint.shader = shader;
    }
    canvas.drawRect(area, paint);
  }

  @override
  bool shouldRepaint(_Light old) =>
      old.shader != shader || old.base != base || old.glow != glow;
}
