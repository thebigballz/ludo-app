import '../../engine/ludo_logic.dart';

int _parseInt(dynamic val, int defaultVal) {
  if (val == null) return defaultVal;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? defaultVal;
}

double _parseDouble(dynamic val, double defaultVal) {
  if (val == null) return defaultVal;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? defaultVal;
}

int? _parseNullableInt(dynamic val) {
  if (val == null) return null;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString());
}

class GameRoomMeta {
  final int gameId;
  final String status;
  final double stakeAmount;
  final double platformFeePercent;
  final double? platformFee;
  final int minPlayers;
  final int maxPlayers;
  final int? canStartAtMs;

  const GameRoomMeta({
    required this.gameId,
    required this.status,
    required this.stakeAmount,
    this.platformFeePercent = 18.0,
    this.platformFee,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.canStartAtMs,
  });

  factory GameRoomMeta.fromJson(Map<dynamic, dynamic> json) {
    return GameRoomMeta(
      gameId:             _parseInt(json['game_id'], 0),
      status:             json['status']?.toString() ?? 'waiting',
      stakeAmount:        _parseDouble(json['stake_amount'], 0.0),
      platformFeePercent: _parseDouble(json['platform_fee_percent'], 18.0),
      platformFee:        json['platform_fee'] != null ? _parseDouble(json['platform_fee'], 0.0) : null,
      minPlayers:         _parseInt(json['min_players'], 2),
      maxPlayers:         _parseInt(json['max_players'], 4),
      canStartAtMs:       _parseNullableInt(json['can_start_at']),
    );
  }

  /// Calculates net prize pot: (stakeAmount * playerCount) - platformFee
  double netPrizePot(int playerCount) {
    final count = playerCount > 0 ? playerCount : minPlayers;
    final totalStakes = stakeAmount * count;
    final fee = platformFee ?? (totalStakes * (platformFeePercent / 100));
    return (totalStakes - fee).clamp(0.0, double.infinity);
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
      userId:      _parseInt(json['user_id'], 0),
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
  final int? turnDeadline;

  const GameRoomState({
    this.currentTurn,
    required this.turnNumber,
    this.diceRoll,
    required this.phase,
    this.winner,
    this.turnDeadline,
  });

  factory GameRoomState.fromJson(Map<dynamic, dynamic> json) {
    return GameRoomState(
      currentTurn:  json['current_turn']?.toString(),
      turnNumber:   _parseInt(json['turn_number'], 0),
      diceRoll:     _parseNullableInt(json['dice_roll']),
      phase:        json['phase']?.toString() ?? 'waiting',
      winner:       json['winner']?.toString(),
      turnDeadline: _parseNullableInt(json['turn_deadline']),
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
        'p1': _parseInt(json['p1'], -1),
        'p2': _parseInt(json['p2'], -1),
        'p3': _parseInt(json['p3'], -1),
        'p4': _parseInt(json['p4'], -1),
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
