import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'quick_reactions_bar.dart';
import 'game_event_ticker.dart';
import 'inline_chat_widget.dart';
import '../data/models/game_room_model.dart';
import '../engine/ludo_logic.dart';
import '../../../core/constants/app_colors.dart';
import '../../../shared/theme/text_styles.dart';

class SubBoardHub extends ConsumerStatefulWidget {
  final String roomId;
  final GameRoomModel room;
  final List<LudoPlayer> players;
  final GameRoomState? state;
  final int userId;
  final ValueChanged<String> onReactionSent;
  final VoidCallback onExpandChat;

  const SubBoardHub({
    super.key,
    required this.roomId,
    required this.room,
    required this.players,
    required this.state,
    required this.userId,
    required this.onReactionSent,
    required this.onExpandChat,
  });

  @override
  ConsumerState<SubBoardHub> createState() => _SubBoardHubState();
}

class _SubBoardHubState extends ConsumerState<SubBoardHub> {
  int _selectedTab = 0; // 0 = Match Feed, 1 = Live Chat

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.surface,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Quick Reaction Strip
          QuickReactionsBar(
            onReactionSelected: widget.onReactionSent,
          ),

          const Divider(color: AppColors.surface, height: 1),

          // Segmented Tab Switcher Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: _TabButton(
                    label: 'Match Feed',
                    icon: Icons.analytics_outlined,
                    isSelected: _selectedTab == 0,
                    onTap: () => setState(() => _selectedTab = 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TabButton(
                    label: 'Live Chat',
                    icon: Icons.chat_bubble_outline_rounded,
                    isSelected: _selectedTab == 1,
                    onTap: () => setState(() => _selectedTab = 1),
                  ),
                ),
              ],
            ),
          ),

          // Tab Content Area (~150px height)
          SizedBox(
            height: 140,
            child: IndexedStack(
              index: _selectedTab,
              children: [
                GameEventTicker(
                  room: widget.room,
                  players: widget.players,
                  state: widget.state,
                  userId: widget.userId,
                ),
                InlineChatWidget(
                  roomId: widget.roomId,
                  onExpandChat: widget.onExpandChat,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.caption.copyWith(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
