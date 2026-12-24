import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'board_component.dart';
import 'pawn_component.dart';
import 'particle_effects.dart';
import 'ludo_logic.dart';
import '../../../core/services/audio_service.dart';

class LudoGame extends FlameGame {
  final String roomId;
  final int currentUserId;
  Function(Pawn) onPawnTapped;

  late BoardComponent _board;
  final Map<PlayerColor, List<Pawn>> allPawns = {};

  LudoGame({
    required this.roomId,
    required this.currentUserId,
    required this.onPawnTapped,
    Map<PlayerColor, List<Pawn>>? initialPawns,
  }) {
    if (initialPawns != null) {
      allPawns.addAll(initialPawns);
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;

    _board = BoardComponent();
    await add(_board);

    for (final pawns in allPawns.values) {
      for (final pawn in pawns) {
        _addPawnComponent(pawn);
      }
    }
  }

  void _addPawnComponent(Pawn pawn) {
    final exists = children.whereType<PawnComponent>().any(
          (c) => c.pawn.id == pawn.id && c.pawn.color == pawn.color,
        );
    if (exists) return;

    add(PawnComponent(
      pawn:           pawn,
      onTapped:       () => onPawnTapped(pawn),
      boardComponent: _board,
    ));
  }

  /// Sync pawn positions from Firebase and ensure components exist for all players.
  void syncPlayers(List<LudoPlayer> players) {
    allPawns.clear();
    for (final player in players) {
      allPawns[player.color] = player.pawns;
    }

    if (!isLoaded) return;

    final activeColors = allPawns.keys.toSet();
    for (final component in children.whereType<PawnComponent>().toList()) {
      if (!activeColors.contains(component.pawn.color)) {
        component.removeFromParent();
      }
    }

    for (final player in players) {
      for (final pawn in player.pawns) {
        _addPawnComponent(pawn);
      }
    }

    for (final component in children.whereType<PawnComponent>()) {
      final playerPawns = allPawns[component.pawn.color];
      if (playerPawns == null) continue;

      final updated = playerPawns.firstWhere(
        (p) => p.id == component.pawn.id,
        orElse: () => component.pawn,
      );

      final prevPos = component.pawn.position;
      final newPos = updated.position;

      // Check for capture event (active -> home)
      if (prevPos >= 0 && newPos == -1) {
        triggerCaptureExplosion(component.position, component.pawn.color);
      }

      // Check for home finish event
      if (prevPos != LudoLogic.finishedPosition && newPos == LudoLogic.finishedPosition) {
        triggerHomeFireworks();
      }

      component.pawn.position = updated.position;
      component.pawn.state    = updated.state;
      component.refreshPosition();
    }
  }

  void triggerCaptureExplosion(Vector2 boardPosition, PlayerColor color) {
    Color pColor;
    switch (color) {
      case PlayerColor.red:    pColor = const Color(0xFFE53935);
      case PlayerColor.green:  pColor = const Color(0xFF43A047);
      case PlayerColor.yellow: pColor = const Color(0xFFFDD835);
      case PlayerColor.blue:   pColor = const Color(0xFF1E88E5);
    }
    add(CaptureExplosionComponent(
      position: boardPosition,
      particleColor: pColor,
    ));
    LudoAudio.pawnCapture();
  }

  void triggerHomeFireworks() {
    final center = Vector2.all(size.x / 2);
    add(HomeVictoryFireworksComponent(centerPosition: center));
    LudoAudio.winFanfare();
  }

  void setValidMoves(List<Pawn> validPawns) {
    final validIds = validPawns.map((p) => '${p.color.name}_${p.id}').toSet();
    for (final component in children.whereType<PawnComponent>()) {
      final key = '${component.pawn.color.name}_${component.pawn.id}';
      component.setHighlighted(validIds.contains(key));
    }
  }

  void clearHighlights() {
    for (final component in children.whereType<PawnComponent>()) {
      component.setHighlighted(false);
    }
  }
}
