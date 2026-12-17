import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/game_room_model.dart';
import '../data/repositories/game_repository.dart';
import '../engine/ludo_logic.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/providers/settings_provider.dart';
import '../../../core/errors/exceptions.dart';
import '../../../core/services/audio_service.dart';

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepository();
});

final gameRoomStreamProvider = StreamProvider.family<GameRoomModel?, String>(
      (ref, String roomId) {
    final repo = ref.watch(gameRepositoryProvider);
    return repo.watchRoom(roomId);
  },
);

final gameStateStreamProvider =
StreamProvider.family<GameRoomState?, String>(
      (ref, String roomId) {
    final repo = ref.watch(gameRepositoryProvider);
    return repo.watchState(roomId);
  },
);

final gamePawnsStreamProvider =
StreamProvider.family<Map<String, PawnPositions>, String>(
      (ref, String roomId) {
    final repo = ref.watch(gameRepositoryProvider);
    return repo.watchPawns(roomId);
  },
);

class GameActionState {
  final bool isStarting;
  final bool isRolling;
  final bool isMoving;
  final bool isSkipping;
  final int? lastRoll;
  final List<int> rollHistory;
  final String? error;

  const GameActionState({
    this.isStarting = false,
    this.isRolling = false,
    this.isMoving = false,
    this.isSkipping = false,
    this.lastRoll,
    this.rollHistory = const [],
    this.error,
  });

  GameActionState copyWith({
    bool? isStarting,
    bool? isRolling,
    bool? isMoving,
    bool? isSkipping,
    int? lastRoll,
    List<int>? rollHistory,
    String? error,
    bool clearError = false,
  }) {
    return GameActionState(
      isStarting: isStarting ?? this.isStarting,
      isRolling: isRolling ?? this.isRolling,
      isMoving: isMoving ?? this.isMoving,
      isSkipping: isSkipping ?? this.isSkipping,
      lastRoll: lastRoll ?? this.lastRoll,
      rollHistory: rollHistory ?? this.rollHistory,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class GameNotifier extends StateNotifier<GameActionState> {
  final GameRepository _repository;
  final int _userId;
  final String _roomId;
  final Ref _ref;

  Future<void>? _activeRollFuture;
  String? _lastSkippedTurnKey;
  String? _lastAutoMovedTurnKey;

  GameNotifier(this._repository, this._userId, this._roomId, this._ref)
      : super(const GameActionState());

  Future<int?> _gameId([int? providedGameId]) async {
    if (providedGameId != null && providedGameId > 0) {
      return providedGameId;
    }

    final roomFromStream = _ref.read(gameRoomStreamProvider(_roomId)).value;
    if (roomFromStream != null && roomFromStream.meta.gameId > 0) {
      return roomFromStream.meta.gameId;
    }

    // Try to fetch from repository as fallback
    final gameId = await _repository.getGameId(_roomId);
    if (gameId != null && gameId > 0) {
      debugPrint('GameId fetched from repository: $gameId');
      return gameId;
    }

    // If we get here, gameId is 0 or null - log for debugging
    debugPrint('GameId lookup failed for room $_roomId');
    debugPrint('Room stream value: ${_ref.read(gameRoomStreamProvider(_roomId)).value?.meta.gameId}');
    debugPrint('Repository result: $gameId');
    return null;
  }

  Future<void> startGame([int? providedGameId]) async {
    if (state.isStarting) return;

    state = state.copyWith(isStarting: true, clearError: true);
    try {
      final gameId = await _gameId(providedGameId);
      if (gameId == null) {
        throw StateError('Game ID is still being initialized. Please wait a moment and try again.');
      }

      await _repository.startGame(gameId);
      if (mounted) {
        state = state.copyWith(isStarting: false);
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isStarting: false,
          error: _messageFromError(e),
        );
      }
    }
  }

  Future<void> rollDice(List<LudoPlayer> players, [int? providedGameId]) async {
    if (state.isRolling || state.isSkipping || state.isMoving || state.isStarting) {
      return;
    }

    state = state.copyWith(isRolling: true, clearError: true);
    final settings = _ref.read(settingsProvider);
    LudoAudio.diceRoll(
      soundEnabled: settings.isSoundEnabled,
      hapticsEnabled: settings.isHapticsEnabled,
    );

    final future = _performRoll(providedGameId);
    _activeRollFuture = future;
    await future;
    if (identical(_activeRollFuture, future)) {
      _activeRollFuture = null;
    }
  }

  Future<void> _performRoll([int? providedGameId]) async {
    try {
      final gameId = await _gameId(providedGameId);
      if (gameId == null) {
        throw StateError('Game ID is unavailable.');
      }

      final roll = await _repository.requestDiceRoll(gameId);
      if (mounted) {
        state = state.copyWith(
          isRolling: false,
          lastRoll: roll,
        );
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isRolling: false,
          error: _messageFromError(e),
        );
      }
    }
  }

  Future<void> skipTurnIfNeeded({
    required int turnNumber,
    required int diceRoll,
    int? providedGameId,
  }) async {
    final turnKey = '$turnNumber:$diceRoll';
    if (_lastSkippedTurnKey == turnKey || state.isSkipping || state.isMoving) {
      return;
    }

    _lastSkippedTurnKey = turnKey;
    state = state.copyWith(isSkipping: true, clearError: true);

    try {
      // Wait for an in-flight /roll HTTP response so we never drop the skip
      // due to Firebase pushing the new dice_roll before HTTP completes.
      if (_activeRollFuture != null) {
        await _activeRollFuture;
      }

      // Brief pause so players can see the rolled die before passing turn.
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;

      final gameId = await _gameId(providedGameId);
      if (gameId == null) {
        throw StateError('Game ID is unavailable.');
      }

      await _repository.skipTurn(gameId);
    } catch (e) {
      _lastSkippedTurnKey = null;
      if (mounted) {
        state = state.copyWith(error: _messageFromError(e));
      }
    } finally {
      if (mounted) {
        state = state.copyWith(isSkipping: false);
      }
    }
  }

  Future<void> autoMoveSinglePawnIfNeeded({
    required Pawn pawn,
    required int turnNumber,
    required int diceRoll,
    required List<LudoPlayer> players,
    int? providedGameId,
  }) async {
    final turnKey = '$turnNumber:$diceRoll:${pawn.id}';
    if (_lastAutoMovedTurnKey == turnKey || state.isMoving || state.isRolling || state.isSkipping) {
      return;
    }

    _lastAutoMovedTurnKey = turnKey;

    // Brief 400ms pause so players can see the dice roll before auto-moving
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    await movePawn(
      pawn,
      diceRoll,
      players,
      providedGameId: providedGameId,
    );
  }

  Future<void> movePawn(
      Pawn pawn,
      int diceRoll,
      List<LudoPlayer> allPlayers, {
      int? providedGameId,
      }) async {
    if (state.isMoving || state.isRolling || state.isSkipping) return;

    state = state.copyWith(isMoving: true, clearError: true);
    try {
      final gameId = await _gameId(providedGameId);
      if (gameId == null) {
        throw StateError('Game ID is unavailable.');
      }

      final pawnIndex = int.parse(pawn.id.replaceFirst('p', '')) - 1;
      await _repository.movePawn(gameId, pawnIndex);
    } catch (e) {
      if (mounted) {
        state = state.copyWith(error: _messageFromError(e));
      }
    } finally {
      if (mounted) {
        state = state.copyWith(isMoving: false);
      }
    }
  }

  Future<void> setConnected(bool connected) async {
    try {
      await _repository.setPlayerConnected(_roomId, _userId, connected);
    } catch (_) {}
  }

  /// Called when entering the game screen — sets up the disconnect handler
  /// to automatically mark the player offline when connection is lost.
  Future<void> setupDisconnectHandler() async {
    try {
      await _repository.setupDisconnectHandler(_roomId, _userId);
    } catch (e) {
      // Silently fail — disconnect handling is best-effort
      debugPrint('Failed to setup disconnect handler: $e');
    }
  }

  String _messageFromError(Object error) {
    if (error is ServerException) return error.message;
    if (error is NetworkException) return 'No internet connection.';
    if (error is UnauthorizedException) return 'Session expired. Please login again.';
    final message = error.toString();
    return message.startsWith('DioException')
        ? 'The server rejected the action. Please try again.'
        : message;
  }
}

final gameProvider = StateNotifierProvider
    .family<GameNotifier, GameActionState, String>(
      (ref, String roomId) {
    final repo = ref.watch(gameRepositoryProvider);
    final userId = ref.watch(authProvider).user?.id ?? 0;
    return GameNotifier(repo, userId, roomId, ref);
  },
);
