import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../../core/services/audio_service.dart';

class DiceComponent extends PositionComponent with TapCallbacks {
  final VoidCallback? onTapped;
  int currentRoll = 1;
  bool isRolling = false;

  double _rollElapsed = 0;
  static const double _rollDuration = 0.6;
  int _displayFace = 1;
  double _rotationAngle = 0;
  double _scaleFactor = 1.0;
  final Random _rnd = Random();

  DiceComponent({
    required Vector2 position,
    required Vector2 size,
    this.onTapped,
  }) : super(position: position, size: size, priority: 20);

  void rollTo(int targetValue) {
    if (isRolling) return;
    isRolling = true;
    currentRoll = targetValue;
    _rollElapsed = 0;
    LudoAudio.diceRoll();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isRolling) return;

    _rollElapsed += dt;
    if (_rollElapsed >= _rollDuration) {
      isRolling = false;
      _displayFace = currentRoll;
      _rotationAngle = 0;
      _scaleFactor = 1.0;
      return;
    }

    final progress = _rollElapsed / _rollDuration;
    _displayFace = _rnd.nextInt(6) + 1;
    _rotationAngle = progress * 4 * pi;
    _scaleFactor = 1.0 + 0.3 * sin(progress * pi);
  }

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final diceRadius = min(size.x, size.y) / 2 * 0.85 * _scaleFactor;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_rotationAngle);

    // Dice Shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: const Offset(3, 4),
          width: diceRadius * 2,
          height: diceRadius * 2,
        ),
        Radius.circular(diceRadius * 0.3),
      ),
      shadowPaint,
    );

    // Dice Face Background
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFFE0E0E0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromCenter(
        center: Offset.zero,
        width: diceRadius * 2,
        height: diceRadius * 2,
      ));

    final borderPaint = Paint()
      ..color = const Color(0xFFB0B0B0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final diceRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: diceRadius * 2,
        height: diceRadius * 2,
      ),
      Radius.circular(diceRadius * 0.3),
    );

    canvas.drawRRect(diceRect, bodyPaint);
    canvas.drawRRect(diceRect, borderPaint);

    // Draw Pips (Dots)
    _drawPips(canvas, _displayFace, diceRadius);

    canvas.restore();
  }

  void _drawPips(Canvas canvas, int face, double radius) {
    final pipPaint = Paint()..color = const Color(0xFF1E1E1E);
    final redPipPaint = Paint()..color = const Color(0xFFE53935);
    final dotRadius = radius * 0.16;
    final offset = radius * 0.45;

    final positions = <Offset>[];

    switch (face) {
      case 1:
        positions.add(Offset.zero);
        break;
      case 2:
        positions.addAll([Offset(-offset, -offset), Offset(offset, offset)]);
        break;
      case 3:
        positions.addAll([
          Offset(-offset, -offset),
          Offset.zero,
          Offset(offset, offset),
        ]);
        break;
      case 4:
        positions.addAll([
          Offset(-offset, -offset),
          Offset(offset, -offset),
          Offset(-offset, offset),
          Offset(offset, offset),
        ]);
        break;
      case 5:
        positions.addAll([
          Offset(-offset, -offset),
          Offset(offset, -offset),
          Offset.zero,
          Offset(-offset, offset),
          Offset(offset, offset),
        ]);
        break;
      case 6:
        positions.addAll([
          Offset(-offset, -offset),
          Offset(offset, -offset),
          Offset(-offset, 0),
          Offset(offset, 0),
          Offset(-offset, offset),
          Offset(offset, offset),
        ]);
        break;
    }

    for (final pos in positions) {
      canvas.drawCircle(pos, dotRadius, face == 1 || face == 4 ? redPipPaint : pipPaint);
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    event.handled = true;
    onTapped?.call();
  }
}
