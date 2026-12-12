class GamePlayerModel {
  final int userId;
  final String color;
  final String? result;
  final String? status;

  const GamePlayerModel({
    required this.userId,
    required this.color,
    this.result,
    this.status,
  });

  factory GamePlayerModel.fromJson(Map<String, dynamic> json) {
    return GamePlayerModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      color:  json['color']?.toString().trim().toLowerCase() ?? 'red',
      result: json['result']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

class GameModel {
  final int id;
  final String firebaseRoomId;
  final String status;
  final double stakeAmount;
  final double platformFee;
  final int minPlayers;
  final int maxPlayers;
  final int? canStartAtMs;
  final int? winnerId;
  final String? startedAt;
  final String? endedAt;
  final List<GamePlayerModel> players;

  const GameModel({
    required this.id,
    required this.firebaseRoomId,
    required this.status,
    required this.stakeAmount,
    required this.platformFee,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.canStartAtMs,
    this.winnerId,
    this.startedAt,
    this.endedAt,
    this.players = const [],
  });

  factory GameModel.fromJson(Map<String, dynamic> json) {
    return GameModel(
      id:             (json['id'] as num?)?.toInt() ?? 0,
      firebaseRoomId: json['firebase_room_id']?.toString() ?? '',
      status:         json['status']?.toString() ?? 'waiting',
      stakeAmount:    double.tryParse(json['stake_amount'].toString()) ?? 0.0,
      platformFee:    double.tryParse(json['platform_fee'].toString()) ?? 0.0,
      minPlayers:     (json['min_players'] as num?)?.toInt() ?? 2,
      maxPlayers:     (json['max_players'] as num?)?.toInt() ?? 4,
      canStartAtMs:   (json['can_start_at_ms'] as num?)?.toInt(),
      winnerId:       (json['winner_id'] as num?)?.toInt(),
      startedAt:      json['started_at']?.toString(),
      endedAt:        json['ended_at']?.toString(),
      players: (json['players'] as List<dynamic>? ?? [])
          .map((p) => GamePlayerModel.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(),
    );
  }

  int get playerCount => players.length;
  int get spotsLeft   => (maxPlayers - playerCount).clamp(0, maxPlayers);
  bool get isFull     => playerCount >= maxPlayers;
  bool get isWaiting  => status == 'waiting';

  // Only consider active players (not forfeited)
  List<GamePlayerModel> get activePlayers =>
      players.where((p) => p.status != 'forfeited').toList();

  int get activePlayerCount => activePlayers.length;

  bool hasPlayer(int userId) {
    return activePlayers.any((p) => p.userId == userId);
  }

  bool hasForfeited(int userId) {
    return players.any((p) => p.userId == userId && p.status == 'forfeited');
  }
}
