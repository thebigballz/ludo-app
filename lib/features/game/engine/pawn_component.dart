import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import 'ludo_logic.dart';
import 'board_component.dart';
import '../../../core/services/audio_service.dart';

class PawnComponent extends CircleComponent with TapCallbacks {
  final Pawn pawn;
  final VoidCallback onTapped;
  final BoardComponent boardComponent;

  bool _isHighlighted = false;
  int  _pawnIndex     = 0;

  // Animation Interpolation
  Vector2 _targetPosition = Vector2.zero();
  Vector2 _startPosition = Vector2.zero();
  bool _isMoving = false;
  double _moveProgress = 0;
  static const double _moveDuration = 0.35; // smooth hop time

  // Pulse & Arrow Animation
  double _pulseTime = 0;

  PawnComponent({
    required this.pawn,
    required this.onTapped,
    required this.boardComponent,
  }) : super(radius: 0);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    priority = 10;
    radius = boardComponent.tileSize * 0.38;
    _pawnIndex = int.parse(pawn.id.replaceAll('p', '')) - 1;
    final pos = boardComponent.positionForPawn(
      pawn.color,
      _pawnIndex,
      pawn.position,
    );
    _targetPosition = pos - Vector2.all(radius);
    position = _targetPosition.clone();
  }

  void refreshPosition() {
    final newPos = boardComponent.positionForPawn(
      pawn.color,
      _pawnIndex,
      pawn.position,
    ) - Vector2.all(radius);

    if ((newPos - position).length > 2.0) {
      _startPosition = position.clone();
      _targetPosition = newPos;
      _isMoving = true;
      _moveProgress = 0;
      priority = 25; // bring moving pawn to top
    } else {
      position = newPos;
    }
  }

  void setHighlighted(bool highlighted) {
    if (pawn.isFinished || pawn.position >= 57) {
      _isHighlighted = false;
      return;
    }
    _isHighlighted = highlighted;
  }

  Color get _pawnColor {
    switch (pawn.color) {
      case PlayerColor.red:    return const Color(0xFFE53935);
      case PlayerColor.green:  return const Color(0xFF43A047);
      case PlayerColor.yellow: return const Color(0xFFFDD835);
      case PlayerColor.blue:   return const Color(0xFF1E88E5);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _pulseTime += dt * 4;

    if (_isMoving) {
      _moveProgress += dt / _moveDuration;
      if (_moveProgress >= 1.0) {
        _isMoving = false;
        position = _targetPosition.clone();
        priority = 10;
        LudoAudio.pawnStep();
      } else {
        // Linear position interpolation
        final lerpPos = _startPosition + (_targetPosition - _startPosition) * _moveProgress;
        // Parabolic arc height for 3D hop effect
        final arcHeight = sin(_moveProgress * pi) * radius * 1.2;
        position = Vector2(lerpPos.x, lerpPos.y - arcHeight);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    // Motion trail / hop scale
    final hopScale = _isMoving ? 1.15 : 1.0;
    final center = Offset(radius, radius);

    // Shadow (separated during hop)
    final shadowDistance = _isMoving ? 8.0 : 2.0;
    final shadowPaint = Paint()
      ..color  = Colors.black38
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, _isMoving ? 6 : 3);
    canvas.drawCircle(
      Offset(center.dx + shadowDistance, center.dy + shadowDistance),
      radius * hopScale,
      shadowPaint,
    );

    // Body
    final bodyPaint = Paint()..color = _pawnColor;
    canvas.drawCircle(center, radius * hopScale, bodyPaint);

    // Highlight ring & pulse halo
    if (_isHighlighted) {
      final pulseScale = 1.2 + 0.15 * sin(_pulseTime);
      final pulsePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.35);
      canvas.drawCircle(center, radius * pulseScale, pulsePaint);

      final ringPaint = Paint()
        ..color       = Colors.white
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawCircle(center, radius - 1, ringPaint);

      // Bouncing Arrow Indicator above Pawn
      _drawFloatingArrow(canvas, center);
    }

    // White inner circle (classic Ludo pawn look)
    final innerPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
    canvas.drawCircle(center, radius * 0.45 * hopScale, innerPaint);
  }

  void _drawFloatingArrow(Canvas canvas, Offset center) {
    final bounceY = -radius - 12 + 4 * sin(_pulseTime * 1.5);
    final path = Path()
      ..moveTo(center.dx, center.dy + bounceY)
      ..lineTo(center.dx - 6, center.dy + bounceY - 10)
      ..lineTo(center.dx + 6, center.dy + bounceY - 10)
      ..close();

    final arrowPaint = Paint()..color = Colors.white;
    canvas.drawPath(path, arrowPaint);
  }

  @override
  void onTapDown(TapDownEvent event) {
    event.handled = true;
    onTapped();
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    return point.distanceTo(Vector2(radius, radius)) <= radius * 1.4;
  }
}
