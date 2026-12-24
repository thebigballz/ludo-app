import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/game_model.dart';
import '../data/repositories/lobby_repository.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../../core/errors/exceptions.dart';

final lobbyRepositoryProvider = Provider<LobbyRepository>((ref) {
  return LobbyRepository();
});

// State
class LobbyState {
  final List<GameModel> tables;
  final bool isLoading;
  final bool isJoining;
  final String? error;
  final String? actionError;
  final double? selectedStake;

  const LobbyState({
    this.tables        = const [],
    this.isLoading     = false,
    this.isJoining     = false,
    this.error,
    this.actionError,
    this.selectedStake,
  });

  LobbyState copyWith({
    List<GameModel>? tables,
    bool? isLoading,
    bool? isJoining,
    String? error,
    bool clearError = false,
    String? actionError,
    bool clearActionError = false,
    double? selectedStake,
    bool clearSelectedStake = false,
  }) {
    return LobbyState(
      tables:        tables ?? this.tables,
      isLoading:     isLoading ?? this.isLoading,
      isJoining:     isJoining ?? this.isJoining,
      error:         clearError ? null : (error ?? this.error),
      actionError:   clearActionError ? null : (actionError ?? this.actionError),
      selectedStake: clearSelectedStake ? null : (selectedStake ?? this.selectedStake),
    );
  }
}

// Notifier
class LobbyNotifier extends StateNotifier<LobbyState> {
  final LobbyRepository _repository;
  final Ref _ref;

  LobbyNotifier(this._repository, this._ref) : super(const LobbyState()) {
    loadTables();
  }

  Future<void> loadTables({double? stakeAmount}) async {
    final effectiveStake = stakeAmount ?? state.selectedStake;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearActionError: true,
    );

    try {
      final tables = await _repository.getTables(stakeAmount: effectiveStake);
      state = state.copyWith(tables: tables, isLoading: false);
    } on NetworkException {
      state = state.copyWith(
        isLoading: false,
        error:     'No internet connection.',
      );
    } on UnauthorizedException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } on ServerException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Something went wrong.');
    }
  }

  void filterByStake(double? stakeAmount) {
    if (stakeAmount == null) {
      state = state.copyWith(clearSelectedStake: true);
    } else {
      state = state.copyWith(selectedStake: stakeAmount);
    }
    loadTables(stakeAmount: stakeAmount);
  }

  Future<GameModel?> joinTable(int gameId) async {
    if (state.isJoining) return null;
    state = state.copyWith(isJoining: true, clearActionError: true);

    try {
      final game = await _repository.joinTable(gameId);
      state = state.copyWith(isJoining: false);
      return game;
    } on UnauthorizedException catch (e) {
      state = state.copyWith(isJoining: false, actionError: e.message);
      return null;
    } on ServerException catch (e) {
      state = state.copyWith(isJoining: false, actionError: e.message);
      return null;
    } on NetworkException {
      state = state.copyWith(
        isJoining:   false,
        actionError: 'No internet connection.',
      );
      return null;
    } catch (e) {
      state = state.copyWith(isJoining: false, actionError: 'Something went wrong.');
      return null;
    }
  }

  Future<bool> leaveTable(int gameId) async {
    state = state.copyWith(clearActionError: true);
    try {
      await _repository.leaveTable(gameId);
      await loadTables();
      return true;
    } on UnauthorizedException catch (e) {
      state = state.copyWith(actionError: e.message);
      return false;
    } on ServerException catch (e) {
      state = state.copyWith(actionError: e.message);
      return false;
    } on NetworkException {
      state = state.copyWith(actionError: 'No internet connection.');
      return false;
    } catch (e) {
      state = state.copyWith(actionError: 'Something went wrong.');
      return false;
    }
  }

  Future<bool> exitGame(int gameId) async {
    state = state.copyWith(clearActionError: true);
    try {
      await _repository.exitGame(gameId);
      await loadTables();
      return true;
    } on UnauthorizedException catch (e) {
      state = state.copyWith(actionError: e.message);
      return false;
    } on ServerException catch (e) {
      state = state.copyWith(actionError: e.message);
      return false;
    } on NetworkException {
      state = state.copyWith(actionError: 'No internet connection.');
      return false;
    } catch (e) {
      state = state.copyWith(actionError: 'Something went wrong.');
      return false;
    }
  }

  Future<void> refreshBalance() async {
    // Trigger wallet provider to refresh
    // This will be called by the UI when needed
    await _ref.read(walletProvider.notifier).refreshBalance();
  }
}

final lobbyProvider = StateNotifierProvider<LobbyNotifier, LobbyState>((ref) {
  return LobbyNotifier(ref.read(lobbyRepositoryProvider), ref);
});
