import '../../engine/ludo_logic.dart';

class GameRoomMeta {
  final int gameId;
  final String status;
  final double stakeAmount;
  final int minPlayers;
  final int maxPlayers;
  final int? canStartAtMs;

  const GameRoomMeta({
    required this.gameId,
    required this.status,
    required this.stakeAmount,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.canStartAtMs,
  });

  factory GameRoomMeta.fromJson(Map<dynamic, dynamic> json) {
    return GameRoomMeta(
      gameId:       (json['game_id'] as num?)?.toInt() ?? 0,
      status:       json['status']?.toString() ?? 'waiting',
      stakeAmount:  (json['stake_amount'] as num?)?.toDouble() ?? 0.0,
      minPlayers:   (json['min_players'] as num?)?.toInt() ?? 2,
      maxPlayers:   (json['max_players'] as num?)?.toInt() ?? 4,
      canStartAtMs: (json['can_start_at'] as num?)?.toInt(),
    );
  }
}

class GameRoomPlayer {
  final int userId;
  final String name;
  final String color;
  final bool isConnected;
  final bool isReady;
  final String? status;

  const GameRoomPlayer({
    required this.userId,
    required this.name,
    required this.color,
    required this.isConnected,
    required this.isReady,
    this.status,
  });

  factory GameRoomPlayer.fromJson(Map<dynamic, dynamic> json) {
    return GameRoomPlayer(
      userId:      (json['user_id'] as num?)?.toInt() ?? 0,
      name:        json['name']?.toString() ?? 'Player',
      color:       json['color']?.toString().trim().toLowerCase() ?? 'red',
      isConnected: json['is_connected'] as bool? ?? false,
      isReady:     json['is_ready'] as bool? ?? false,
      status:      json['status']?.toString(),
    );
  }

  PlayerColor get playerColor {
    switch (color) {
      case 'red':    return PlayerColor.red;
      case 'green':  return PlayerColor.green;
      case 'yellow': return PlayerColor.yellow;
      case 'blue':   return PlayerColor.blue;
      default:       return PlayerColor.red;
    }
  }

  bool get isForfeited => status == 'forfeited';
}

class GameRoomState {
  final String? currentTurn;
  final int turnNumber;
  final int? diceRoll;
  final String phase;
  final String? winner;

  const GameRoomState({
    this.currentTurn,
    required this.turnNumber,
    this.diceRoll,
    required this.phase,
    this.winner,
  });

  factory GameRoomState.fromJson(Map<dynamic, dynamic> json) {
    return GameRoomState(
      currentTurn: json['current_turn']?.toString(),
      turnNumber:  (json['turn_number'] as num?)?.toInt() ?? 0,
      diceRoll:    (json['dice_roll'] as num?)?.toInt(),
      phase:       json['phase']?.toString() ?? 'waiting',
      winner:      json['winner']?.toString(),
    );
  }
}

class PawnPositions {
  final Map<String, int> positions;

  const PawnPositions({required this.positions});

  factory PawnPositions.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) {
      return const PawnPositions(
        positions: {'p1': -1, 'p2': -1, 'p3': -1, 'p4': -1},
      );
    }
    return PawnPositions(
      positions: {
        'p1': (json['p1'] as num?)?.toInt() ?? -1,
        'p2': (json['p2'] as num?)?.toInt() ?? -1,
        'p3': (json['p3'] as num?)?.toInt() ?? -1,
        'p4': (json['p4'] as num?)?.toInt() ?? -1,
      },
    );
  }
}

class GameRoomModel {
  final GameRoomMeta meta;
  final Map<String, GameRoomPlayer> players;
  final GameRoomState state;
  final Map<String, PawnPositions> pawns;

  const GameRoomModel({
    required this.meta,
    required this.players,
    required this.state,
    required this.pawns,
  });

  factory GameRoomModel.fromJson(Map<dynamic, dynamic> json) {
    // Players
    final playersMap = <String, GameRoomPlayer>{};
    final rawPlayers = json['players'];
    if (rawPlayers != null && rawPlayers is Map) {
      rawPlayers.forEach((key, value) {
        if (value != null && value is Map) {
          playersMap[key.toString()] = GameRoomPlayer.fromJson(value);
        }
      });
    }

    // Pawns
    final pawnsMap = <String, PawnPositions>{};
    final rawPawns = json['pawns'];
    if (rawPawns != null && rawPawns is Map) {
      rawPawns.forEach((key, value) {
        pawnsMap[key.toString()] = PawnPositions.fromJson(
          value is Map ? value : null,
        );
      });
    }

    // Meta
    final rawMeta = json['meta'];
    final meta = rawMeta != null && rawMeta is Map
        ? GameRoomMeta.fromJson(rawMeta)
        : const GameRoomMeta(gameId: 0, status: 'waiting', stakeAmount: 0);

    // State
    final rawState = json['state'];
    final state = rawState != null && rawState is Map
        ? GameRoomState.fromJson(rawState)
        : const GameRoomState(turnNumber: 0, phase: 'waiting');

    return GameRoomModel(
      meta:    meta,
      players: playersMap,
      state:   state,
      pawns:   pawnsMap,
    );
  }
}
