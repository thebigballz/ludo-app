import 'package:dio/dio.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/endpoints.dart';
import '../models/game_room_model.dart';

class GameRepository {
  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final Dio _dio = ApiClient.instance;

  DatabaseReference _roomRef(String roomId) =>
      _db.ref('games/$roomId');

  Stream<GameRoomModel?> watchRoom(String roomId) {
    return _roomRef(roomId).onValue.map((event) {
      if (!event.snapshot.exists) return null;
      final data = event.snapshot.value;
      if (data == null || data is! Map) return null;
      try {
        return GameRoomModel.fromJson(data);
      } catch (e) {
        return null;
      }
    });
  }

  Stream<GameRoomState?> watchState(String roomId) {
    return _roomRef(roomId).child('state').onValue.map((event) {
      if (!event.snapshot.exists) return null;
      final data = event.snapshot.value;
      if (data == null || data is! Map) return null;
      try {
        return GameRoomState.fromJson(data);
      } catch (e) {
        return null;
      }
    });
  }

  Stream<Map<String, PawnPositions>> watchPawns(String roomId) {
    return _roomRef(roomId).child('pawns').onValue.map((event) {
      if (!event.snapshot.exists) return {};
      final raw = event.snapshot.value;
      if (raw == null || raw is! Map) return {};
      final result = <String, PawnPositions>{};
      try {
        raw.forEach((key, value) {
          result[key.toString()] = PawnPositions.fromJson(
            value is Map ? value : null,
          );
        });
      } catch (_) {}
      return result;
    });
  }

  Future<int?> getGameId(String roomId) async {
    try {
      final snapshot = await _roomRef(roomId).child('meta/game_id').get();
      final value = snapshot.value;
      if (value != null) {
        final parsed = value is num ? value.toInt() : int.tryParse(value.toString());
        if (parsed != null && parsed > 0) return parsed;
      }
    } catch (_) {}

    try {
      final roomSnap = await _roomRef(roomId).get();
      final val = roomSnap.value;
      if (val is Map) {
        final meta = val['meta'];
        if (meta is Map) {
          final gid = meta['game_id'];
          final parsed = gid is num ? gid.toInt() : int.tryParse(gid?.toString() ?? '');
          if (parsed != null && parsed > 0) return parsed;
        }
      }
    } catch (_) {}

    return null;
  }

  /// Ask the Laravel API to start a waiting game once min players & timer are met.
  Future<void> startGame(int gameId) async {
    try {
      await _dio.post(Endpoints.startGame(gameId));
    } on DioException catch (e) {
      ApiClient.handleError(e);
    }
  }

  /// Ask the Laravel API to generate the authoritative dice roll.
  Future<int> requestDiceRoll(int gameId) async {
    try {
      final response = await _dio.post(Endpoints.rollDice(gameId));
      final data = response.data;

      final roll = data is Map ? (data['dice_roll'] as num?)?.toInt() : null;
      if (roll == null) {
        throw StateError('Invalid dice-roll response from server.');
      }

      return roll;
    } on DioException catch (e) {
      ApiClient.handleError(e);
    }
  }

  /// Ask the Laravel API to validate and apply a pawn move.
  Future<void> movePawn(int gameId, int pawnIndex) async {
    try {
      await _dio.post(
        Endpoints.movePawn(gameId),
        data: {'pawn_index': pawnIndex},
      );
    } on DioException catch (e) {
      ApiClient.handleError(e);
    }
  }

  /// Ask the Laravel API to advance the turn when no legal pawn move exists or timeout occurred.
  Future<void> skipTurn(
    int gameId, {
    bool forceTimeout = false,
    int? turnNumber,
  }) async {
    try {
      await _dio.post(
        Endpoints.skipTurn(gameId),
        data: {
          if (forceTimeout) 'force_timeout': true,
          if (turnNumber != null) 'turn_number': turnNumber,
        },
      );
    } on DioException catch (e) {
      ApiClient.handleError(e);
    }
  }

  /// Watches Firebase RTDB's built-in `.info/connected` presence node.
  Stream<bool> watchConnectionState() {
    return _db.ref('.info/connected').onValue.map((event) {
      return event.snapshot.value == true;
    });
  }

  /// Forces Firebase RTDB to re-establish its socket connection.
  Future<void> goOnline() async {
    await _db.goOnline();
  }

  Future<void> setPlayerConnected(
      String roomId,
      int userId,
      bool connected,
      ) async {
    await _roomRef(roomId).child('players/user_$userId').update({
      'is_connected': connected,
      'last_seen': ServerValue.timestamp,
    });
  }

  /// Sets up an onDisconnect handler to mark the player as disconnected
  /// when the client loses Firebase connection.
  Future<void> setupDisconnectHandler(
      String roomId,
      int userId,
      ) async {
    final playerRef = _roomRef(roomId).child('players/user_$userId');

    // When Firebase detects the connection is dropping, set is_connected to false.
    await playerRef.onDisconnect().update({
      'is_connected': false,
      'last_seen': ServerValue.timestamp,
    });
  }
}
