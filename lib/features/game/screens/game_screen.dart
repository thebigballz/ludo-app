import 'dart:async';
import 'dart:core';
import 'dart:math';
import 'package:flame/game.dart' as flame;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/audio_service.dart';
import '../../chat/screens/chat_screen.dart';
import '../../chat/providers/chat_provider.dart';
import '../providers/game_provider.dart';
import '../../lobby/providers/lobby_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../engine/ludo_game.dart';
import '../engine/ludo_logic.dart';
import '../data/models/game_room_model.dart';
import '../widgets/sub_board_hub.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../shared/theme/text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/utils/formatters.dart';

class GameScreen extends ConsumerStatefulWidget {
  final String roomId;
  const GameScreen({super.key, required this.roomId});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  LudoGame? _ludoGame;
  late final GameNotifier _gameNotifier;
  Timer? _countdownTimer;
  Timer? _turnTimeoutTimer;
  final List<_FloatingReaction> _activeReactions = [];
  final Set<String> _processedMessageIds = {};

  @override
  void initState() {
    super.initState();
    _gameNotifier = ref.read(gameProvider(widget.roomId).notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _gameNotifier.setConnected(true);
      _gameNotifier.setupDisconnectHandler();
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final room = ref.read(gameRoomStreamProvider(widget.roomId)).value;
      final phase = ref.read(gameStateStreamProvider(widget.roomId)).value?.phase ?? 'waiting';
      final canStartAtMs = room?.meta.canStartAtMs;
      if (phase == 'waiting' && canStartAtMs != null) {
        setState(() {});
      }
    });

    // Initial check for immediate enable/disable when game loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final room = ref.read(gameRoomStreamProvider(widget.roomId)).value;
      if (room?.meta.gameId == 0 || room?.meta.gameId == null) {
        setState(() {});
      }
    });

    _turnTimeoutTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _checkTurnTimeout(),
    );
  }

  @override
  void dispose() {
    _turnTimeoutTimer?.cancel();
    _countdownTimer?.cancel();
    _gameNotifier.setConnected(false);
    super.dispose();
  }

  void _checkTurnTimeout() {
    final userId = ref.read(authProvider).user?.id ?? 0;
    final state = ref.read(gameStateStreamProvider(widget.roomId)).value;
    final room = ref.read(gameRoomStreamProvider(widget.roomId)).value;
    if (state == null || room == null) return;

    if (state.phase == 'waiting' || state.phase == 'finished') return;
    final deadline = state.turnDeadline;
    if (deadline == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final isMyTurn = state.currentTurn == 'user_$userId';

    if (isMyTurn && now >= deadline) {
      ref.read(gameProvider(widget.roomId).notifier).skipTurnIfNeeded(
        turnNumber: state.turnNumber,
        diceRoll: state.diceRoll ?? 0,
        providedGameId: room.meta.gameId,
        forceTimeout: true,
      );
    } else if (!isMyTurn && now >= deadline + 2000) {
      ref.read(gameProvider(widget.roomId).notifier).skipTurnIfNeeded(
        turnNumber: state.turnNumber,
        diceRoll: state.diceRoll ?? 0,
        providedGameId: room.meta.gameId,
        forceTimeout: true,
      );
    }
  }

  void _onPawnTapped(Pawn pawn) {
    final userId    = ref.read(authProvider).user?.id ?? 0;
    final room      = ref.read(gameRoomStreamProvider(widget.roomId)).value;
    final roomState = ref.read(gameStateStreamProvider(widget.roomId)).value;
    final pawns     = ref.read(gamePawnsStreamProvider(widget.roomId)).value ?? {};

    if (room == null || roomState == null) return;

    final diceRoll = roomState.diceRoll;
    if (roomState.phase != 'moving') return;
    if (roomState.currentTurn != 'user_$userId') return;
    if (diceRoll == null) return;

    final players = _sortedPlayers(room, pawns);
    final currentPlayer = _playerForUser(players, userId);
    if (currentPlayer == null) return;
    if (pawn.color != currentPlayer.color) return;

    final validPawns = LudoLogic.validMoves(currentPlayer, diceRoll);
    if (!validPawns.any((p) => p.id == pawn.id)) return;

    ref.read(gameProvider(widget.roomId).notifier).movePawn(
      pawn,
      diceRoll,
      players,
      providedGameId: room.meta.gameId,
    );
  }

  void _triggerReaction(String reaction) {
    // Send reaction to chat stream — Firebase broadcast will spawn
    // floating particle overlays across ALL connected devices simultaneously!
    ref.read(chatProvider(widget.roomId).notifier).sendMessage(reaction);
  }

  Future<void> _handleExitGame() async {
    final room = ref.read(gameRoomStreamProvider(widget.roomId)).value;
    final gameStatus = room?.meta.status ?? 'waiting';
    final phase = room?.state.phase ?? 'waiting';
    final gameId = room?.meta.gameId;

    // For finished games, simply return to lobby
    if (gameStatus == 'finished' || phase == 'finished') {
      if (mounted) context.go('/lobby');
      return;
    }

    // For waiting games, user can leave table (stake refunded)
    if (gameStatus == 'waiting' || phase == 'waiting') {
      if (mounted && gameId != null && gameId > 0) {
        await ref.read(lobbyProvider.notifier).leaveTable(gameId);
      }
      if (mounted) context.go('/lobby');
      return;
    }

    // For active games (status == 'active' or phase == 'rolling' / 'moving'),
    // user MUST be prompted with the Forfeit warning dialog.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Forfeit Game?', style: AppTextStyles.heading3),
        content: const Text(
          'Exiting now counts as a loss and you will forfeit your stake. '
          'The game will continue without you.',
          style: AppTextStyles.bodySecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Forfeit'),
          ),
        ],
      ),
    );

    if ((confirmed ?? false) && mounted) {
      final effectiveGameId = (gameId != null && gameId > 0)
          ? gameId
          : await ref.read(gameRepositoryProvider).getGameId(widget.roomId);

      if (effectiveGameId != null && effectiveGameId > 0) {
        final success = await ref.read(lobbyProvider.notifier).exitGame(effectiveGameId);
        if (!success && mounted) {
          final error = ref.read(lobbyProvider).actionError;
          AppSnackbar.error(context, error ?? 'Failed to forfeit game.');
          return;
        }
      }

      if (mounted) {
        context.go('/lobby');
      }
    }
  }

  List<LudoPlayer> _sortedPlayers(
      GameRoomModel room, Map<String, PawnPositions> pawns) {
    final players = _buildPlayers(room, pawns);
    const colorOrder = [
      PlayerColor.red,
      PlayerColor.green,
      PlayerColor.yellow,
      PlayerColor.blue,
    ];
    players.sort((a, b) =>
        colorOrder.indexOf(a.color).compareTo(colorOrder.indexOf(b.color)));
    return players;
  }

  List<LudoPlayer> _buildPlayers(
      GameRoomModel room, Map<String, PawnPositions> pawns) {
    final players = <LudoPlayer>[];

    room.players.forEach((key, roomPlayer) {
      final userId = int.tryParse(key.replaceAll('user_', ''));
      if (userId == null) return;

      final player = LudoPlayer(
        userId: userId,
        name:   roomPlayer.name,
        color:  roomPlayer.playerColor,
      );

      final pawnPositions = pawns[key];
      if (pawnPositions != null) {
        pawnPositions.positions.forEach((pawnId, position) {
          final pawn = player.pawns.firstWhere(
                (p) => p.id == pawnId,
            orElse: () => player.pawns.first,
          );
          pawn.position = position;
          pawn.state = position == -1
              ? PawnState.home
              : position == LudoLogic.finishedPosition
              ? PawnState.finished
              : PawnState.active;
        });
      }

      players.add(player);
    });

    return players;
  }

  LudoPlayer? _playerForUser(List<LudoPlayer> players, int userId) {
    for (final player in players) {
      if (player.userId == userId) return player;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final String roomId   = widget.roomId;
    final userId          = ref.watch(authProvider).user?.id ?? 0;
    final roomAsync       = ref.watch(gameRoomStreamProvider(widget.roomId));
    final stateAsync      = ref.watch(gameStateStreamProvider(widget.roomId));
    final pawnsAsync      = ref.watch(gamePawnsStreamProvider(widget.roomId) as ProviderListenable<dynamic>);
    final gameActions     = ref.watch(gameProvider(widget.roomId));

    // Surface server / network errors for roll, move, skip, and start actions
    ref.listen<GameActionState>(gameProvider(widget.roomId), (prev, next) {
      if (next.error != null && next.error != prev?.error && mounted) {
        AppSnackbar.error(context, next.error!);
      }
    });

    // Listen to game turn state changes
    ref.listen(gameStateStreamProvider(widget.roomId), (prev, next) {
      final prevState = prev?.value;
      final nextState = next.value;
      if (nextState == null) return;

      final phaseChanged = prevState?.phase != nextState.phase;
      final rollChanged  = prevState?.diceRoll != nextState.diceRoll;
      final turnChanged  = prevState?.turnNumber != nextState.turnNumber;
      if (!phaseChanged && !rollChanged && !turnChanged) return;

      if (rollChanged && nextState.diceRoll != null) {
        _ludoGame?.rollDice3D(nextState.diceRoll!);
      }

      if (nextState.phase != 'moving') return;
      if (nextState.diceRoll == null) return;
      if (nextState.currentTurn != 'user_$userId') return;

      final room = roomAsync.value;
      if (room == null || room.meta.status == 'finished' || nextState.phase == 'finished') return;

      final pawns   = pawnsAsync.value ?? {};
      final players = _sortedPlayers(room, pawns);
      final me      = _playerForUser(players, userId);
      if (me == null || me.hasWon) return;

      final validPawns = LudoLogic.validMoves(me, nextState.diceRoll!);

      if (validPawns.isEmpty) {
        ref.read(gameProvider(roomId).notifier).skipTurnIfNeeded(
          turnNumber: nextState.turnNumber,
          diceRoll: nextState.diceRoll!,
          providedGameId: room.meta.gameId,
        );
      } else if (validPawns.length == 1) {
        ref.read(gameProvider(roomId).notifier).autoMoveSinglePawnIfNeeded(
          pawn: validPawns.first,
          turnNumber: nextState.turnNumber,
          diceRoll: nextState.diceRoll!,
          players: players,
          providedGameId: room.meta.gameId,
        );
      }
    });

    // Listen to incoming chat/reaction messages to spawn synchronized floating overlays across all devices
    ref.listen(chatMessagesProvider(widget.roomId), (prev, next) {
      final messages = next.value;
      if (messages == null || messages.isEmpty) return;

      final room = roomAsync.value;
      if (room == null) return;
      final pawns = pawnsAsync.value ?? {};
      final players = _sortedPlayers(room, pawns);

      final now = DateTime.now();

      for (final msg in messages) {
        if (_processedMessageIds.contains(msg.id)) continue;
        _processedMessageIds.add(msg.id);

        // Only animate messages created within the last 8 seconds
        final age = now.difference(msg.dateTime).inSeconds;
        if (age > 8) continue;

        final sender = players.firstWhere(
          (p) => p.userId == msg.userId,
          orElse: () => LudoPlayer(
            userId: msg.userId,
            name: msg.name,
            color: PlayerColor.red,
          ),
        );

        if (mounted) {
          setState(() {
            _activeReactions.add(_FloatingReaction(
              id: msg.id,
              emoji: msg.message,
              senderName: msg.name,
              senderColor: sender.color,
            ));
          });
        }
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleExitGame();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: roomAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (room) {
            if (room == null) {
              return const Center(child: Text('Room not found'));
            }

            final roomState = stateAsync.value;
            final pawns     = pawnsAsync.value ?? {};
            final players   = _sortedPlayers(room, pawns);
            final isMyTurn  = roomState?.currentTurn == 'user_$userId';
            final phase     = roomState?.phase ?? 'waiting';
            final diceRoll  = roomState?.diceRoll;
            final me        = _playerForUser(players, userId);

            if (_ludoGame == null && players.isNotEmpty) {
              _ludoGame = LudoGame(
                roomId:        widget.roomId,
                currentUserId: userId,
                onPawnTapped:  _onPawnTapped,
                onDiceTapped:  () {
                  if (phase == 'rolling' && isMyTurn && !gameActions.isRolling) {
                    ref.read(gameProvider(widget.roomId).notifier).rollDice(players, room.meta.gameId);
                  }
                },
                initialPawns: {
                  for (final p in players) p.color: p.pawns,
                },
              );
            } else if (_ludoGame != null && players.isNotEmpty) {
              _ludoGame!.onPawnTapped = _onPawnTapped;
              _ludoGame!.onDiceTapped = () {
                if (phase == 'rolling' && isMyTurn && !gameActions.isRolling) {
                  ref.read(gameProvider(widget.roomId).notifier).rollDice(players, room.meta.gameId);
                }
              };
              _ludoGame!.syncPlayers(players);

              if (phase == 'moving' && isMyTurn && diceRoll != null && me != null) {
                _ludoGame!.setValidMoves(LudoLogic.validMoves(me, diceRoll));
              } else {
                _ludoGame!.clearHighlights();
              }
            }

            final winnerId = roomState?.winner ?? room.state.winner;
            final isWinner = winnerId == 'user_$userId';

            return Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      _TopBar(
                        room:        room,
                        userBalance: ref.watch(walletProvider).wallet?.balance ?? 0,
                        onExit:      _handleExitGame,
                        onChat:      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ChatScreen(roomId: widget.roomId),
                          ),
                        ),
                      ),

                      _PlayerIndicators(
                        players:        players,
                        currentTurn:    roomState?.currentTurn,
                        userId:         userId,
                        turnDeadlineMs: roomState?.turnDeadline,
                      ),

                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(4),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: _ludoGame != null
                                      ? flame.GameWidget(game: _ludoGame!)
                                      : const Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),

                              SubBoardHub(
                                roomId: widget.roomId,
                                room: room,
                                players: players,
                                state: roomState,
                                userId: userId,
                                onReactionSent: _triggerReaction,
                                onExpandChat: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ChatScreen(roomId: widget.roomId),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      _BottomControls(
                        playerCount:  players.length,
                        minPlayers:   room.meta.minPlayers,
                        maxPlayers:   room.meta.maxPlayers,
                        canStartAtMs: room.meta.canStartAtMs,
                        gameId:       room.meta.gameId,
                        isMyTurn:     isMyTurn,
                        phase:        phase,
                        lastRoll:     diceRoll ?? gameActions.lastRoll,
                        isStarting:   gameActions.isStarting,
                        isRolling:    gameActions.isRolling,
                        isMoving:     gameActions.isMoving,
                        isSkipping:   gameActions.isSkipping,
                        hasValidMoves: phase == 'moving' &&
                            isMyTurn &&
                            diceRoll != null &&
                            me != null &&
                            LudoLogic.validMoves(me, diceRoll).isNotEmpty,
                        onRoll: () => ref
                            .read(gameProvider(roomId).notifier)
                            .rollDice(players, room.meta.gameId),
                        onStartGame: () => ref
                            .read(gameProvider(roomId).notifier)
                            .startGame(room.meta.gameId),
                      ),

                      if (phase == 'finished' || room.meta.status == 'finished' || winnerId != null || (me?.hasWon ?? false))
                        _WinnerBanner(
                          isWinner: isWinner || (me?.hasWon ?? false),
                          onExit:   () => context.go('/lobby'),
                        ),
                    ],
                  ),
                ),

                // Floating reaction particle overlay stack
                ..._activeReactions.map((reaction) => _FloatingReactionOverlay(
                  key: ValueKey(reaction.id),
                  reaction: reaction,
                  onComplete: () {
                    if (mounted) {
                      setState(() {
                        _activeReactions.removeWhere((r) => r.id == reaction.id);
                      });
                    }
                  },
                )),
              ],
            );
          },
        ),
      ),
    );
  }
}

// -------------------------------------------------------
// Floating Reaction Overlay Model & Widget
// -------------------------------------------------------

class _FloatingReaction {
  final String id;
  final String emoji;
  final String senderName;
  final PlayerColor senderColor;

  _FloatingReaction({
    required this.id,
    required this.emoji,
    required this.senderName,
    required this.senderColor,
  });
}

class _FloatingReactionOverlay extends StatefulWidget {
  final _FloatingReaction reaction;
  final VoidCallback onComplete;

  const _FloatingReactionOverlay({
    super.key,
    required this.reaction,
    required this.onComplete,
  });

  @override
  State<_FloatingReactionOverlay> createState() => _FloatingReactionOverlayState();
}

class _FloatingReactionOverlayState extends State<_FloatingReactionOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _dy;
  late Animation<double> _opacity;
  late Animation<double> _scale;

  Color _colorForPlayer(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:    return AppColors.red;
      case PlayerColor.green:  return AppColors.green;
      case PlayerColor.yellow: return AppColors.yellow;
      case PlayerColor.blue:   return AppColors.blue;
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _dy = Tween<double>(begin: 0.0, end: -280.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 1.0, curve: Curves.easeIn),
      ),
    );

    _scale = Tween<double>(begin: 0.7, end: 1.2).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.elasticOut),
      ),
    );

    _controller.forward().then((_) => widget.onComplete());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerColor = _colorForPlayer(widget.reaction.senderColor);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          bottom: 140 - _dy.value,
          left: MediaQuery.of(context).size.width / 2 - 90,
          child: Opacity(
            opacity: _opacity.value.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: _scale.value,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: playerColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: playerColor.withValues(alpha: 0.4),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: playerColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.reaction.senderName,
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.reaction.emoji,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// -------------------------------------------------------
// Sub-widgets
// -------------------------------------------------------

class _TopBar extends StatelessWidget {
  final GameRoomModel room;
  final double userBalance;
  final VoidCallback onExit;
  final VoidCallback onChat;

  const _TopBar({
    required this.room,
    required this.userBalance,
    required this.onExit,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color:   AppColors.surface,
      child: Row(
        children: [
          IconButton(
            icon:      const Icon(Icons.close, color: AppColors.textPrimary),
            onPressed: onExit,
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Stake: ${Formatters.currency(room.meta.stakeAmount)}',
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'Bal: ${Formatters.currency(userBalance)}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon:      const Icon(Icons.chat, color: AppColors.textPrimary),
            onPressed: onChat,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color:        AppColors.card,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${room.players.length}/${room.meta.maxPlayers}',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerIndicators extends StatelessWidget {
  final List<LudoPlayer> players;
  final String? currentTurn;
  final int userId;
  final int? turnDeadlineMs;

  const _PlayerIndicators({
    required this.players,
    required this.currentTurn,
    required this.userId,
    this.turnDeadlineMs,
  });

  Color _colorForPlayer(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:    return AppColors.red;
      case PlayerColor.green:  return AppColors.green;
      case PlayerColor.yellow: return AppColors.yellow;
      case PlayerColor.blue:   return AppColors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color:   AppColors.surface,
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        spacing: 8,
        runSpacing: 6,
        children: players.map((player) {
          final isActive = currentTurn == 'user_${player.userId}';
          final isMe     = player.userId == userId;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding:  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? _colorForPlayer(player.color).withValues(alpha: 0.2)
                  : AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isActive
                    ? _colorForPlayer(player.color)
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width:  10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _colorForPlayer(player.color),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isMe ? 'You (${player.name})' : player.name,
                  style: AppTextStyles.caption.copyWith(
                    color: isActive
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight:
                    isActive ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                if (isActive && turnDeadlineMs != null) ...[
                  const SizedBox(width: 6),
                  _TurnTimerRing(
                    turnDeadlineMs: turnDeadlineMs!,
                    baseColor: _colorForPlayer(player.color),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TurnTimerRing extends StatefulWidget {
  final int turnDeadlineMs;
  final Color baseColor;

  const _TurnTimerRing({
    required this.turnDeadlineMs,
    required this.baseColor,
  });

  @override
  State<_TurnTimerRing> createState() => _TurnTimerRingState();
}

class _TurnTimerRingState extends State<_TurnTimerRing> {
  Timer? _timer;
  int _remainingSecs = 30;

  @override
  void initState() {
    super.initState();
    _updateTime();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _updateTime());
  }

  void _updateTime() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final diff = widget.turnDeadlineMs - now;
    final secs = (diff / 1000).ceil().clamp(0, 30);

    if (secs != _remainingSecs && secs <= 5 && secs > 0) {
      LudoAudio.timerTick();
    }

    if (mounted) {
      setState(() {
        _remainingSecs = secs;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWarning = _remainingSecs <= 10;
    final isCritical = _remainingSecs <= 5;
    final color = isCritical
        ? AppColors.error
        : (isWarning ? AppColors.warning : AppColors.success);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            '${_remainingSecs}s',
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomControls extends StatefulWidget {
  final int playerCount;
  final int minPlayers;
  final int maxPlayers;
  final int? canStartAtMs;
  final int? gameId;
  final bool isMyTurn;
  final String phase;
  final int? lastRoll;
  final bool isStarting;
  final bool isRolling;
  final bool isMoving;
  final bool isSkipping;
  final bool hasValidMoves;
  final VoidCallback onRoll;
  final VoidCallback onStartGame;

  const _BottomControls({
    required this.playerCount,
    required this.minPlayers,
    required this.maxPlayers,
    required this.canStartAtMs,
    required this.gameId,
    required this.isMyTurn,
    required this.phase,
    required this.lastRoll,
    required this.isStarting,
    required this.isRolling,
    required this.isMoving,
    required this.isSkipping,
    required this.hasValidMoves,
    required this.onRoll,
    required this.onStartGame,
  });

  @override
  State<_BottomControls> createState() => _BottomControlsState();
}

class _BottomControlsState extends State<_BottomControls>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;
  final Random _rnd = Random();
  int _animatedFace = 1;
  Timer? _faceCycleTimer;

  bool get _canRoll =>
      widget.playerCount >= widget.minPlayers &&
      widget.isMyTurn &&
      widget.phase == 'rolling' &&
      !widget.isRolling &&
      !widget.isSkipping;

  int get _remainingStartSeconds {
    final targetMs = widget.canStartAtMs;
    if (targetMs == null) return 0;
    final diffMs = targetMs - DateTime.now().millisecondsSinceEpoch;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
  }

  @override
  void didUpdateWidget(covariant _BottomControls oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isRolling && !oldWidget.isRolling) {
      _startRollAnimation();
    } else if (!widget.isRolling && oldWidget.isRolling) {
      _stopRollAnimation();
    } else if (widget.lastRoll != null &&
        widget.lastRoll != oldWidget.lastRoll &&
        !widget.isRolling) {
      // Animate briefly for opponent rolls as well
      _triggerQuickSpin();
    }
  }

  void _startRollAnimation() {
    _faceCycleTimer?.cancel();
    _spinController.repeat();
    _faceCycleTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted) return;
      setState(() {
        _animatedFace = _rnd.nextInt(6) + 1;
      });
    });
  }

  void _stopRollAnimation() {
    _faceCycleTimer?.cancel();
    _faceCycleTimer = null;
    if (_spinController.isAnimating) {
      _spinController.animateTo(1.0, duration: const Duration(milliseconds: 180));
    }
  }

  void _triggerQuickSpin() {
    _faceCycleTimer?.cancel();
    _spinController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _faceCycleTimer?.cancel();
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.phase == 'waiting') {
      final hasMinPlayers = widget.playerCount >= widget.minPlayers;
      final remaining = _remainingStartSeconds;
      final canStartAtMs = widget.canStartAtMs;
      final gameId = widget.gameId;
      final hasValidGameId = gameId != null && gameId > 0;
      final timerExpired = canStartAtMs != null && canStartAtMs <= DateTime.now().millisecondsSinceEpoch;

      return Container(
        padding: const EdgeInsets.all(16),
        color: AppColors.surface,
        child: Row(
          children: [
            Expanded(
              child: Text(
                !hasMinPlayers
                    ? 'Waiting for players (${widget.playerCount}/${widget.maxPlayers})...'
                    : remaining > 0
                        ? 'Waiting for more players (${widget.playerCount}/${widget.maxPlayers}) — Start unlocks in ${remaining}s'
                        : '${widget.playerCount}/${widget.maxPlayers} players ready! You can start now.',
                style: AppTextStyles.bodySecondary,
              ),
            ),
            if (hasMinPlayers && timerExpired) ...[
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: hasValidGameId && !widget.isStarting
                    ? widget.onStartGame
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      hasValidGameId ? AppColors.primary : AppColors.card,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 44),
                ),
                child: widget.isStarting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(timerExpired ? 'Start Game' : 'Start (${remaining}s)'),
              ),
            ],
          ],
        ),
      );
    }

    final displayRoll = widget.isRolling
        ? _animatedFace
        : widget.lastRoll;

    return Container(
      padding: const EdgeInsets.all(16),
      color:   AppColors.surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          GestureDetector(
            onTap: _canRoll ? widget.onRoll : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width:  72,
              height: 72,
              decoration: BoxDecoration(
                color: _canRoll ? AppColors.primary : AppColors.card,
                borderRadius: BorderRadius.circular(16),
                boxShadow: _canRoll
                    ? [
                  BoxShadow(
                    color:      AppColors.primary.withValues(alpha: 0.4),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ]
                    : [],
              ),
              child: widget.isSkipping
                  ? const Center(
                child: CircularProgressIndicator(
                  color:       Colors.white,
                  strokeWidth: 2,
                ),
              )
                  : AnimatedBuilder(
                animation: _spinController,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _spinController.value * 2 * pi,
                    child: child,
                  );
                },
                child: Center(
                  child: Text(
                    displayRoll != null ? _diceEmoji(displayRoll) : '🎲',
                    style: const TextStyle(fontSize: 36),
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _statusText(),
                style:     AppTextStyles.bodySecondary,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _diceEmoji(int roll) {
    const emojis = ['⚀', '⚁', '⚂', '⚃', '⚄', '⚅'];
    return emojis[(roll - 1).clamp(0, 5)];
  }

  String _statusText() {
    if (widget.playerCount < widget.minPlayers || widget.phase == 'waiting') {
      return 'Waiting for players...';
    }
    if (widget.phase == 'finished') return 'Game over!';
    if (!widget.isMyTurn)           return 'Waiting for opponent...';
    if (widget.isRolling)           return 'Rolling dice...';
    if (widget.isSkipping)          return 'No valid moves — passing turn...';
    if (widget.phase == 'rolling')  return 'Your turn — tap dice to roll';
    if (widget.isMoving)            return 'Moving pawn...';
    if (widget.phase == 'moving' && !widget.hasValidMoves) {
      return 'No valid moves — passing turn...';
    }
    if (widget.phase == 'moving') return 'Tap a highlighted pawn to move';
    return '';
  }
}

class _WinnerBanner extends StatelessWidget {
  final bool isWinner;
  final VoidCallback onExit;

  const _WinnerBanner({
    required this.isWinner,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width:   double.infinity,
      padding: const EdgeInsets.all(20),
      color:   isWinner ? AppColors.success : AppColors.error,
      child: Column(
        children: [
          Text(
            isWinner ? '🏆 You Won!' : '😔 You Lost',
            style: AppTextStyles.heading2,
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: onExit,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.background,
            ),
            child: const Text('Back to Lobby'),
          ),
        ],
      ),
    );
  }
}
