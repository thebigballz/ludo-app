import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../shared/theme/text_styles.dart';

class QuickReactionsBar extends StatelessWidget {
  final ValueChanged<String> onReactionSelected;

  const QuickReactionsBar({
    super.key,
    required this.onReactionSelected,
  });

  static const List<String> _emojis = [
    '👏', '😂', '🔥', '😭', '🎯', '🚀', '🎲', '🏆', '😱', '👍'
  ];

  static const List<String> _taunts = [
    'Good Luck!',
    'Ouch!',
    'Hurry up!',
    'Nice move!',
    'GG!',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          ..._emojis.map((emoji) => _EmojiChip(
            emoji: emoji,
            onTap: () => onReactionSelected(emoji),
          )),
          const VerticalDivider(
            color: AppColors.card,
            indent: 6,
            endIndent: 6,
            width: 16,
          ),
          ..._taunts.map((taunt) => _TauntChip(
            text: taunt,
            onTap: () => onReactionSelected(taunt),
          )),
        ],
      ),
    );
  }
}

class _EmojiChip extends StatefulWidget {
  final String emoji;
  final VoidCallback onTap;

  const _EmojiChip({required this.emoji, required this.onTap});

  @override
  State<_EmojiChip> createState() => _EmojiChipState();
}

class _EmojiChipState extends State<_EmojiChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scale = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    _controller.forward().then((_) => _controller.reverse());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ScaleTransition(
        scale: _scale,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _handleTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Text(
                widget.emoji,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TauntChip extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const _TauntChip({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                text,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
