import 'dart:math';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

class CaptureExplosionComponent extends PositionComponent {
  final Color particleColor;
  final List<_Particle> _particles = [];
  final Random _rnd = Random();
  double _elapsed = 0;
  static const double _duration = 0.8;

  CaptureExplosionComponent({
    required Vector2 position,
    required this.particleColor,
  }) : super(position: position, priority: 100);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    for (int i = 0; i < 20; i++) {
      final angle = _rnd.nextDouble() * 2 * pi;
      final speed = 60 + _rnd.nextDouble() * 120;
      _particles.add(_Particle(
        velocity: Vector2(cos(angle) * speed, sin(angle) * speed),
        radius: 3 + _rnd.nextDouble() * 5,
        color: i % 2 == 0 ? particleColor : Colors.white,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
      return;
    }

    final progress = _elapsed / _duration;
    for (final p in _particles) {
      p.position += p.velocity * dt;
      p.opacity = (1.0 - progress).clamp(0.0, 1.0);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final p in _particles) {
      final paint = Paint()
        ..color = p.color.withValues(alpha: p.opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(p.position.x, p.position.y), p.radius, paint);
    }
  }
}

class HomeVictoryFireworksComponent extends PositionComponent {
  final List<_ConfettiParticle> _particles = [];
  final Random _rnd = Random();
  double _elapsed = 0;
  static const double _duration = 2.0;

  HomeVictoryFireworksComponent({required Vector2 centerPosition})
      : super(position: centerPosition, priority: 100);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final colors = [
      const Color(0xFFE53935),
      const Color(0xFF43A047),
      const Color(0xFFFDD835),
      const Color(0xFF1E88E5),
      Colors.purple,
      Colors.orange,
    ];

    for (int i = 0; i < 40; i++) {
      final angle = _rnd.nextDouble() * 2 * pi;
      final speed = 80 + _rnd.nextDouble() * 180;
      _particles.add(_ConfettiParticle(
        velocity: Vector2(cos(angle) * speed, sin(angle) * speed - 100),
        size: Vector2(6 + _rnd.nextDouble() * 6, 6 + _rnd.nextDouble() * 6),
        color: colors[_rnd.nextInt(colors.length)],
        rotationSpeed: (_rnd.nextDouble() - 0.5) * 10,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
      return;
    }

    final progress = _elapsed / _duration;
    for (final p in _particles) {
      p.velocity.y += 150 * dt; // gravity
      p.position += p.velocity * dt;
      p.rotation += p.rotationSpeed * dt;
      p.opacity = (1.0 - progress).clamp(0.0, 1.0);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final p in _particles) {
      canvas.save();
      canvas.translate(p.position.x, p.position.y);
      canvas.rotate(p.rotation);

      final paint = Paint()
        ..color = p.color.withValues(alpha: p.opacity)
        ..style = PaintingStyle.fill;

      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.size.x, height: p.size.y),
        paint,
      );
      canvas.restore();
    }
  }
}

class _Particle {
  Vector2 position = Vector2.zero();
  final Vector2 velocity;
  final double radius;
  final Color color;
  double opacity = 1.0;

  _Particle({
    required this.velocity,
    required this.radius,
    required this.color,
  });
}

class _ConfettiParticle {
  Vector2 position = Vector2.zero();
  Vector2 velocity;
  final Vector2 size;
  final Color color;
  final double rotationSpeed;
  double rotation = 0;
  double opacity = 1.0;

  _ConfettiParticle({
    required this.velocity,
    required this.size,
    required this.color,
    required this.rotationSpeed,
  });
}
