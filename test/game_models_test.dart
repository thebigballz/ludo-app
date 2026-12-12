import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_app/features/game/data/models/game_room_model.dart';
import 'package:ludo_app/features/game/engine/ludo_logic.dart';
import 'package:ludo_app/features/lobby/data/models/game_model.dart';

void main() {
  group('GameModel', () {
    test('parses minPlayers, maxPlayers, canStartAtMs and spotsLeft accurately', () {
      final game = GameModel.fromJson({
        'id': 12,
        'firebase_room_id': 'room_abc',
        'status': 'waiting',
        'stake_amount': '100.00',
        'platform_fee': '20.00',
        'min_players': 2,
        'max_players': 4,
        'can_start_at_ms': 1700000060000,
        'players': [
          {'user_id': 1, 'color': 'red'},
          {'user_id': 2, 'color': 'GREEN'},
        ],
      });

      expect(game.minPlayers, 2);
      expect(game.maxPlayers, 4);
      expect(game.canStartAtMs, 1700000060000);
      expect(game.playerCount, 2);
      expect(game.spotsLeft, 2);
      expect(game.isFull, isFalse);
      expect(game.players[1].color, 'green');
    });
  });

  group('GameRoomModel', () {
    test('parses distinct normalized player colors and meta timer', () {
      final room = GameRoomModel.fromJson({
        'meta': {
          'game_id': 12,
          'status': 'waiting',
          'stake_amount': 100,
          'min_players': 2,
          'max_players': 3,
          'can_start_at': 1700000060000,
        },
        'players': {
          'user_1': {'user_id': 1, 'name': 'Alice', 'color': 'red', 'is_connected': true},
          'user_2': {'user_id': 2, 'name': 'Bob', 'color': 'GREEN', 'is_connected': true},
          'user_3': {'user_id': 3, 'name': 'Cara', 'color': 'yellow', 'is_connected': true},
        },
        'state': {
          'current_turn': 'user_2',
          'turn_number': 3,
          'dice_roll': 6,
          'phase': 'moving',
        },
      });

      expect(room.meta.minPlayers, 2);
      expect(room.meta.maxPlayers, 3);
      expect(room.meta.canStartAtMs, 1700000060000);
      expect(room.players['user_1']?.playerColor, PlayerColor.red);
      expect(room.players['user_2']?.playerColor, PlayerColor.green);
      expect(room.players['user_3']?.playerColor, PlayerColor.yellow);
      expect(room.state.diceRoll, 6);
      expect(room.state.turnNumber, 3);
    });
  });
}
