import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'jelly_shader_loader.dart';

/// Live animated values fed into the shader each frame.
class _JellyUniforms extends ChangeNotifier {
  double time = 0;
  double seedPrev = 0;
  double seed = 0;
  double morph = 1;
  Color colorA = Colors.purple;
  Color colorB = Colors.cyan;
  double gloss = 0.8;
  double translucency = 0.5;
  double droplets = 4;
  double widthScale = 1.0;
  double heightScale = 1.0;
  double organic = 0.75;
  double roundness = 0.65;
  double depth = 0.60;
  double splashMode = 0.0;
  double dropSize = 1.0;
  double dropWidth = 1.0;
  double dropHeight = 1.0;
  double dropSpread = 1.0;
  double dropFluid = 0.35;

  void tick() => notifyListeners();
}

/// Real-time SDF metaball jelly rendered with a [ui.FragmentShader].
///
/// Seed changes morph smoothly (elastic), while colour / gloss / translucency
/// / droplet count / shape dimensions ease exponentially toward their targets.
class JellyBlob extends StatefulWidget {
  const JellyBlob({
    super.key,
    required this.program,
    required this.colorA,
    required this.colorB,
    required this.seed,
    required this.gloss,
    required this.translucency,
    required this.droplets,
    this.widthScale = 1.0,
    this.heightScale = 1.0,
    this.organic = 0.75,
    this.roundness = 0.65,
    this.depth = 0.60,
    this.splashMode = 0.0,
    this.dropSize = 1.0,
    this.dropWidth = 1.0,
    this.dropHeight = 1.0,
    this.dropSpread = 1.0,
    this.dropFluid = 0.35,
    this.pixelScale = 1,
    this.animate = true,
  });

  final ui.FragmentProgram program;
  final Color colorA;
  final Color colorB;
  final double seed;
  final double gloss;
  final double translucency;
  final double droplets;
  final double widthScale;
  final double heightScale;
  final double organic;
  final double roundness;
  final double depth;
  final double splashMode;
  final double dropSize;
  final double dropWidth;
  final double dropHeight;
  final double dropSpread;
  final double dropFluid;

  /// Physical pixels per logical pixel at which the blob is rasterised.
  final double pixelScale;
  final bool animate;

  @override
  State<JellyBlob> createState() => _JellyBlobState();
}

class _JellyBlobState extends State<JellyBlob> with TickerProviderStateMixin {
  late final ui.FragmentShader _shader = widget.program.fragmentShader();
  final _JellyUniforms _u = _JellyUniforms();
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
    value: 1,
  );
  late final Animation<double> _morphCurve =
      CurvedAnimation(parent: _morph, curve: Curves.easeOutBack);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _u
      ..seedPrev = widget.seed
      ..seed = widget.seed
      ..colorA = widget.colorA
      ..colorB = widget.colorB
      ..gloss = widget.gloss
      ..translucency = widget.translucency
      ..droplets = widget.droplets
      ..widthScale = widget.widthScale
      ..heightScale = widget.heightScale
      ..organic = widget.organic
      ..roundness = widget.roundness
      ..depth = widget.depth
      ..splashMode = widget.splashMode
      ..dropSize = widget.dropSize
      ..dropWidth = widget.dropWidth
      ..dropHeight = widget.dropHeight
      ..dropSpread = widget.dropSpread
      ..dropFluid = widget.dropFluid;
    _morph.addListener(_u.tick);
    _ticker.start();
  }

  @override
  void didUpdateWidget(covariant JellyBlob old) {
    super.didUpdateWidget(old);
    if (old.seed != widget.seed) {
      _u
        ..seedPrev = old.seed
        ..seed = widget.seed;
      _morph.forward(from: 0);
    }
    if (!widget.animate) {
      _snap();
    }
  }

  void _snap() {
    _u
      ..colorA = widget.colorA
      ..colorB = widget.colorB
      ..gloss = widget.gloss
      ..translucency = widget.translucency
      ..droplets = widget.droplets
      ..widthScale = widget.widthScale
      ..heightScale = widget.heightScale
      ..organic = widget.organic
      ..roundness = widget.roundness
      ..depth = widget.depth
      ..splashMode = widget.splashMode
      ..dropSize = widget.dropSize
      ..dropWidth = widget.dropWidth
      ..dropHeight = widget.dropHeight
      ..dropSpread = widget.dropSpread
      ..dropFluid = widget.dropFluid
      ..tick();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    final k = 1 - math.exp(-dt * 9);
    if (widget.animate) _u.time += dt;
    _u
      ..colorA = Color.lerp(_u.colorA, widget.colorA, k)!
      ..colorB = Color.lerp(_u.colorB, widget.colorB, k)!
      ..gloss += (widget.gloss - _u.gloss) * k
      ..translucency += (widget.translucency - _u.translucency) * k
      ..droplets += (widget.droplets - _u.droplets) * k
      ..widthScale += (widget.widthScale - _u.widthScale) * k
      ..heightScale += (widget.heightScale - _u.heightScale) * k
      ..organic += (widget.organic - _u.organic) * k
      ..roundness += (widget.roundness - _u.roundness) * k
      ..depth += (widget.depth - _u.depth) * k
      ..splashMode += (widget.splashMode - _u.splashMode) * k
      ..dropSize += (widget.dropSize - _u.dropSize) * k
      ..dropWidth += (widget.dropWidth - _u.dropWidth) * k
      ..dropHeight += (widget.dropHeight - _u.dropHeight) * k
      ..dropSpread += (widget.dropSpread - _u.dropSpread) * k
      ..dropFluid += (widget.dropFluid - _u.dropFluid) * k
      ..morph = _morphCurve.value
      ..tick();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _morph.dispose();
    _u.dispose();
    _shader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _JellyPainter(
        shader: _shader,
        u: _u,
        pixelScale: widget.pixelScale,
      ),
      size: Size.infinite,
    );
  }
}

class _JellyPainter extends CustomPainter {
  _JellyPainter({required this.shader, required this.u, required this.pixelScale})
      : super(repaint: u);

  final ui.FragmentShader shader;
  final _JellyUniforms u;
  final double pixelScale;

  void _setColor(int index, Color c) {
    shader
      ..setFloat(index, c.r)
      ..setFloat(index + 1, c.g)
      ..setFloat(index + 2, c.b)
      ..setFloat(index + 3, c.a);
  }

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(JellyUniform.sizeW, size.width)
      ..setFloat(JellyUniform.sizeH, size.height)
      ..setFloat(JellyUniform.time, u.time)
      ..setFloat(JellyUniform.seedPrev, u.seedPrev)
      ..setFloat(JellyUniform.seed, u.seed)
      ..setFloat(JellyUniform.morph, u.morph)
      ..setFloat(JellyUniform.gloss, u.gloss)
      ..setFloat(JellyUniform.translucency, u.translucency)
      ..setFloat(JellyUniform.droplets, u.droplets)
      ..setFloat(JellyUniform.pixelScale, pixelScale)
      ..setFloat(JellyUniform.width, u.widthScale)
      ..setFloat(JellyUniform.height, u.heightScale)
      ..setFloat(JellyUniform.organic, u.organic)
      ..setFloat(JellyUniform.roundness, u.roundness)
      ..setFloat(JellyUniform.depth, u.depth)
      ..setFloat(JellyUniform.splashMode, u.splashMode)
      ..setFloat(JellyUniform.dropSize, u.dropSize)
      ..setFloat(JellyUniform.dropWidth, u.dropWidth)
      ..setFloat(JellyUniform.dropHeight, u.dropHeight)
      ..setFloat(JellyUniform.dropSpread, u.dropSpread)
      ..setFloat(JellyUniform.dropFluid, u.dropFluid);
    _setColor(JellyUniform.colorA, u.colorA);
    _setColor(JellyUniform.colorB, u.colorB);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _JellyPainter old) =>
      old.pixelScale != pixelScale || old.shader != shader || old.u != u;
}
