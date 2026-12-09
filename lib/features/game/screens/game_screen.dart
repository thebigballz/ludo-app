import 'dart:core';
import 'package:flame/game.dart' as flame;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../chat/screens/chat_screen.dart';
import '../../chat/providers/chat_provider.dart';
import '../providers/game_provider.dart';
import '../engine/ludo_game.dart';
import '../engine/ludo_logic.dart';
import '../data/models/game_room_model.dart';
import '../widgets/sub_board_hub.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../shared/theme/text_styles.dart';
import '../../../core/utils/formatters.dart';

class GameScreen extends ConsumerStatefulWidget {
  final String roomId;
  const GameScreen({super.key, required this.roomId});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  LudoGame? _ludoGame;
  final List<_FloatingReaction> _activeReactions = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(gameProvider(widget.roomId).notifier).setConnected(true);
      // Setup the disconnect handler to automatically mark the player offline
      // when the Firebase connection is lost.
      ref.read(gameProvider(widget.roomId).notifier).setupDisconnectHandler();
    });
  }

  @override
  void dispose() {
    ref.read(gameProvider(widget.roomId).notifier).setConnected(false);
    super.dispose();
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
    );
  }

  void _triggerReaction(String reaction) {
    // Send message to chat stream
    ref.read(chatProvider(widget.roomId).notifier).sendMessage(reaction);

    // Spawn floating particle locally
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _activeReactions.add(_FloatingReaction(id: id, emoji: reaction));
    });
  }

  Future<void> _handleExitGame() async {
    final phase = ref.read(gameStateStreamProvider(widget.roomId)).value?.phase;
    if (phase == 'finished' || phase == 'waiting') {
      if (mounted) {
        context.go('/lobby');
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Leave Game?', style: AppTextStyles.heading3),
        content: const Text(
          'Leaving an active game will count as a loss '
              'and your stake will be forfeited.',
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
                backgroundColor: AppColors.error),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if ((confirmed ?? false) && mounted) {
      context.go('/lobby');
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

    ref.listen(gameStateStreamProvider(widget.roomId), (prev, next) {
      final prevState = prev?.value;
      final nextState = next.value;
      if (nextState == null) return;

      final phaseChanged = prevState?.phase != nextState.phase;
      final rollChanged  = prevState?.diceRoll != nextState.diceRoll;
      if (!phaseChanged && !rollChanged) return;

      if (nextState.phase != 'moving') return;
      if (nextState.diceRoll == null) return;
      if (nextState.currentTurn != 'user_$userId') return;

      final room = roomAsync.value;
      if (room == null) return;

      final pawns   = pawnsAsync.value ?? {};
      final players = _sortedPlayers(room, pawns);
      final me      = _playerForUser(players, userId);
      if (me == null) return;

      if (LudoLogic.validMoves(me, nextState.diceRoll!).isEmpty) {
        ref.read(gameProvider(roomId).notifier).skipTurnIfNeeded(players);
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

            if (_ludoGame == null && players.isNotEmpty) {
              _ludoGame = LudoGame(
                roomId:        widget.roomId,
                currentUserId: userId,
                onPawnTapped:  _onPawnTapped,
                initialPawns: {
                  for (final p in players) p.color: p.pawns,
                },
              );
            } else if (_ludoGame != null && players.isNotEmpty) {
              _ludoGame!.onPawnTapped = _onPawnTapped;
              _ludoGame!.syncPlayers(players);

              if (phase == 'moving' && isMyTurn && diceRoll != null) {
                final me = players.firstWhere((p) => p.userId == userId);
                _ludoGame!.setValidMoves(LudoLogic.validMoves(me, diceRoll));
              } else {
                _ludoGame!.clearHighlights();
              }
            }

            final winnerId = room.state.winner;
            final isWinner = winnerId == 'user_$userId';

            return Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      _TopBar(
                        room:   room,
                        onExit: _handleExitGame,
                        onChat: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ChatScreen(roomId: widget.roomId),
                          ),
                        ),
                      ),

                      _PlayerIndicators(
                        players:     players,
                        currentTurn: roomState?.currentTurn,
                        userId:      userId,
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
                        playerCount: players.length,
                        isMyTurn:    isMyTurn,
                        phase:       phase,
                        lastRoll:    diceRoll,
                        isRolling:   gameActions.isRolling,
                        isMoving:    gameActions.isMoving,
                        isSkipping:  gameActions.isSkipping,
                        hasValidMoves: phase == 'moving' &&
                            isMyTurn &&
                            diceRoll != null &&
                            _playerForUser(players, userId) != null &&
                            LudoLogic.validMoves(
                              _playerForUser(players, userId)!,
                              diceRoll,
                            ).isNotEmpty,
                        onRoll: () => ref
                            .read(gameProvider(roomId).notifier)
                            .rollDice(players),
                      ),

                      if (phase == 'finished')
                        _WinnerBanner(
                          isWinner: isWinner,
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
                    setState(() {
                      _activeReactions.removeWhere((r) => r.id == reaction.id);
                    });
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

  _FloatingReaction({required this.id, required this.emoji});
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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _dy = Tween<double>(begin: 0.0, end: -280.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.6, 1.0, curve: Curves.easeIn),
      ),
    );

    _scale = Tween<double>(begin: 0.8, end: 2.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.4, curve: Curves.elasticOut),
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          bottom: 140 - _dy.value,
          left: MediaQuery.of(context).size.width / 2 - 20,
          child: Opacity(
            opacity: _opacity.value.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: _scale.value,
              child: Text(
                widget.reaction.emoji,
                style: const TextStyle(fontSize: 36),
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
  final VoidCallback onExit;
  final VoidCallback onChat;

  const _TopBar({
    required this.room,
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
            child: Text(
              'Stake: ${Formatters.currency(room.meta.stakeAmount)}',
              style:     AppTextStyles.heading3,
              textAlign: TextAlign.center,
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
              '${room.players.length}/2',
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

  const _PlayerIndicators({
    required this.players,
    required this.currentTurn,
    required this.userId,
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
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
                if (isActive) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.circle, size: 6, color: AppColors.success),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _BottomControls extends StatelessWidget {
  final int playerCount;
  final bool isMyTurn;
  final String phase;
  final int? lastRoll;
  final bool isRolling;
  final bool isMoving;
  final bool isSkipping;
  final bool hasValidMoves;
  final VoidCallback onRoll;

  const _BottomControls({
    required this.playerCount,
    required this.isMyTurn,
    required this.phase,
    required this.lastRoll,
    required this.isRolling,
    required this.isMoving,
    required this.isSkipping,
    required this.hasValidMoves,
    required this.onRoll,
  });

  bool get _canRoll =>
      playerCount >= 2 && isMyTurn && phase == 'rolling' && !isRolling && !isSkipping;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      color:   AppColors.surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          GestureDetector(
            onTap: _canRoll ? onRoll : null,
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
              child: (isRolling || isSkipping)
                  ? const Center(
                child: CircularProgressIndicator(
                  color:       Colors.white,
                  strokeWidth: 2,
                ),
              )
                  : Center(
                child: Text(
                  lastRoll != null ? _diceEmoji(lastRoll!) : '🎲',
                  style: const TextStyle(fontSize: 36),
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
    return emojis[roll - 1];
  }

  String _statusText() {
    if (playerCount < 2 || phase == 'waiting') return 'Waiting for players...';
    if (phase == 'finished') return 'Game over!';
    if (!isMyTurn)           return 'Waiting for opponent...';
    if (isSkipping)          return 'No valid moves — passing turn...';
    if (phase == 'rolling')  return 'Your turn — tap dice to roll';
    if (isMoving)            return 'Moving pawn...';
    if (phase == 'moving' && !hasValidMoves) {
      return 'No valid moves — passing turn...';
    }
    if (phase == 'moving') return 'Tap a highlighted pawn to move';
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
