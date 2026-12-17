import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../providers/settings_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/theme/text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authProvider.notifier).refreshUser();
      ref.read(walletProvider.notifier).loadWallet();
    });
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Logout', style: AppTextStyles.heading3),
        content: const Text(
          'Are you sure you want to log out of your account?',
          style: AppTextStyles.bodySecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if ((confirmed ?? false) && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (!mounted) return;
      context.go('/login');
    }
  }

  void _showHowToPlayDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('How to Play Ludo', style: AppTextStyles.heading3),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('1. Rolling a 6 lets a pawn enter the board from Home.', style: AppTextStyles.bodySecondary),
              SizedBox(height: 8),
              Text('2. Rolling a 6 or capturing an opponent pawn grants an Extra Turn.', style: AppTextStyles.bodySecondary),
              SizedBox(height: 8),
              Text('3. Starred tiles and entry squares are Safe Spots where pawns cannot be captured.', style: AppTextStyles.bodySecondary),
              SizedBox(height: 8),
              Text('4. Navigate all 4 pawns around the board into the Center Finish to Win the match!', style: AppTextStyles.bodySecondary),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }

  void _showKycSheet(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final idController   = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Account Verification (KYC)', style: AppTextStyles.heading3),
            const SizedBox(height: 8),
            const Text(
              'Submit your National ID / Passport details to verify your account.',
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Full Legal Name',
                hintText: 'John Doe',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: idController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'National ID / Passport Number',
                hintText: '12345678',
                prefixIcon: Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 24),
            Consumer(
              builder: (ctx, ref, _) {
                final isLoading = ref.watch(authProvider).isLoading;
                return ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final idNum = idController.text.trim();
                          if (name.isEmpty || idNum.isEmpty) return;

                          final success = await ref
                              .read(authProvider.notifier)
                              .submitKyc(idNumber: idNum, fullName: name);

                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);

                          if (success) {
                            AppSnackbar.success(
                              context,
                              'KYC submitted and account verified!',
                            );
                          } else {
                            final error = ref.read(authProvider).error;
                            AppSnackbar.error(
                              context,
                              error ?? AppStrings.error,
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Submit Verification'),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState   = ref.watch(authProvider);
    final settings    = ref.watch(settingsProvider);
    final walletState = ref.watch(walletProvider);
    final user        = authState.user;

    final isKycVerified = user?.kycStatus == 'verified';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Settings', style: AppTextStyles.heading3),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // User Identity Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      (user?.name.isNotEmpty ?? false)
                          ? user!.name[0].toUpperCase()
                          : 'U',
                      style: AppTextStyles.heading2.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user?.name ?? 'User',
                                style: AppTextStyles.heading3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: isKycVerified ? null : () => _showKycSheet(context, ref),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical:   2,
                                ),
                                decoration: BoxDecoration(
                                  color: isKycVerified
                                      ? AppColors.success.withValues(alpha: 0.15)
                                      : AppColors.warning.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isKycVerified
                                        ? AppColors.success
                                        : AppColors.warning,
                                  ),
                                ),
                                child: Text(
                                  isKycVerified ? 'Verified' : 'Verify Account',
                                  style: AppTextStyles.caption.copyWith(
                                    fontSize: 10,
                                    color: isKycVerified
                                        ? AppColors.success
                                        : AppColors.warning,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.phone ?? '',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (user?.email != null && user!.email!.isNotEmpty)
                          Text(
                            user.email!,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textHint,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Quick Stats Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Wallet Balance', style: AppTextStyles.caption),
                        const SizedBox(height: 4),
                        Text(
                          Formatters.currency(walletState.wallet?.balance ?? 0),
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Won', style: AppTextStyles.caption),
                        const SizedBox(height: 4),
                        Text(
                          Formatters.currency(walletState.wallet?.totalWon ?? 0),
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Section: Appearance & Themes
            const Text('Appearance', style: AppTextStyles.caption),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('App Theme', style: AppTextStyles.body),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Dark'),
                          selected: settings.themeMode == ThemeMode.dark,
                          onSelected: (_) => ref
                              .read(settingsProvider.notifier)
                              .setThemeMode(ThemeMode.dark),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Light'),
                          selected: settings.themeMode == ThemeMode.light,
                          onSelected: (_) => ref
                              .read(settingsProvider.notifier)
                              .setThemeMode(ThemeMode.light),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('System'),
                          selected: settings.themeMode == ThemeMode.system,
                          onSelected: (_) => ref
                              .read(settingsProvider.notifier)
                              .setThemeMode(ThemeMode.system),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Section: Audio & Gameplay Preferences
            const Text('Gameplay Preferences', style: AppTextStyles.caption),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Sound Effects (SFX)', style: AppTextStyles.body),
                    subtitle: const Text('Dice roll, pawn hop, and win fanfare', style: AppTextStyles.caption),
                    value: settings.isSoundEnabled,
                    onChanged: (val) => ref.read(settingsProvider.notifier).toggleSound(val),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Haptic Feedback', style: AppTextStyles.body),
                    subtitle: const Text('Vibrations on dice roll and pawn moves', style: AppTextStyles.caption),
                    value: settings.isHapticsEnabled,
                    onChanged: (val) => ref.read(settingsProvider.notifier).toggleHaptics(val),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Auto-Advance Single Pawn', style: AppTextStyles.body),
                    subtitle: const Text('Automatically hop pawn when only 1 valid move exists', style: AppTextStyles.caption),
                    value: settings.isAutoMoveEnabled,
                    onChanged: (val) => ref.read(settingsProvider.notifier).toggleAutoMove(val),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Section: Support & Info
            const Text('Support & Information', style: AppTextStyles.caption),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.help_outline, color: AppColors.primary),
                    title: const Text('How to Play & Ludo Rules', style: AppTextStyles.body),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _showHowToPlayDialog,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline, color: AppColors.info),
                    title: const Text('App Version', style: AppTextStyles.body),
                    trailing: Text(
                      'v1.0.0',
                      style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Logout Button
            ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),

      // Bottom nav
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor:     AppColors.surface,
        selectedItemColor:   AppColors.primary,
        unselectedItemColor: AppColors.textHint,
        currentIndex: 3,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon:  Icon(Icons.table_chart),
            label: 'Lobby',
          ),
          BottomNavigationBarItem(
            icon:  Icon(Icons.account_balance_wallet),
            label: 'Wallet',
          ),
          BottomNavigationBarItem(
            icon:  Icon(Icons.leaderboard),
            label: 'Leaderboard',
          ),
          BottomNavigationBarItem(
            icon:  Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        onTap: (index) {
          if (index == 0) context.go('/lobby');
          if (index == 1) context.push('/wallet');
          if (index == 2) context.push('/leaderboard');
        },
      ),
    );
  }
}
