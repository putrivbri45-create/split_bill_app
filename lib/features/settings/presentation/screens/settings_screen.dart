import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/routes.dart';
import '../../../../config/theme.dart';
import '../cubit/settings_cubit.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Pengaturan',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, settings) {
            final isDark = settings.isDarkMode;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.cardBorder),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      children: [
                        _buildNavTile(
                          context,
                          icon: Icons.person_outline_rounded,
                          title: 'Profil Saya',
                          onTap: () => Navigator.pushNamed(context, AppRoutes.editProfile),
                        ),
                        _divider(palette),
                        _buildNavTile(
                          context,
                          icon: Icons.notifications_none_rounded,
                          title: 'Notifikasi',
                          onTap: () => Navigator.pushNamed(context, AppRoutes.notifications),
                        ),
                        _divider(palette),
                        _buildNavTile(
                          context,
                          icon: Icons.category_outlined,
                          title: 'Kategori Pengeluaran',
                          onTap: () => Navigator.pushNamed(context, AppRoutes.expenseCategories),
                        ),
                        _divider(palette),
                        _buildNavTile(
                          context,
                          icon: Icons.language_rounded,
                          title: 'Bahasa',
                          trailingText: settings.language,
                          onTap: () => _showLanguageDialog(context, settings.language),
                        ),
                        _divider(palette),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: palette.mintTint,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.dark_mode_outlined,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  'Mode Gelap',
                                  style: AppText.titleMedium.copyWith(
                                    color: palette.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: isDark,
                                activeTrackColor: AppColors.primary,
                                onChanged: (val) {
                                  context.read<SettingsCubit>().toggleTheme(val);
                                },
                              ),
                            ],
                          ),
                        ),
                        _divider(palette),
                        _buildNavTile(
                          context,
                          icon: Icons.info_outline_rounded,
                          title: 'Tentang Aplikasi',
                          onTap: () => _showAboutDialog(context),
                        ),
                        _divider(palette),
                        _buildNavTile(
                          context,
                          icon: Icons.help_outline_rounded,
                          title: 'Bantuan',
                          onTap: () => _showHelpDialog(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Preview card ("Contoh Tampilan") matching reference #1
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1A222D) : const Color(0xFF1E2631),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: isDark ? const Color(0xFF2D3A4B) : const Color(0xFF2B3544),
                      ),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Contoh Tampilan',
                          style: AppText.labelMedium.copyWith(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF10141D) : const Color(0xFF141A23),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.primaryContainer.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: AppColors.primaryFixed,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Patungan',
                                style: AppText.headlineSm.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.primaryContainer.withValues(alpha: 0.25)
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  isDark ? 'Mode Gelap Aktif' : 'Mode Terang Aktif',
                                  style: AppText.labelSm.copyWith(
                                    color: isDark ? AppColors.primaryFixed : Colors.white70,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _divider(AppPalette palette) {
    return Divider(height: 1, indent: 64, color: palette.cardBorder);
  }

  Widget _buildNavTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? trailingText,
    required VoidCallback onTap,
  }) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.mintTint,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: AppText.titleMedium.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText,
                style: AppText.bodySm.copyWith(
                  color: palette.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(Icons.chevron_right_rounded, color: palette.outline, size: 20),
          ],
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context, String current) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Bahasa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['Indonesia', 'English'].map((lang) {
            final selected = current == lang;
            return ListTile(
              title: Text(lang),
              trailing: selected
                  ? const Icon(Icons.check_circle_rounded, color: AppColors.primaryContainer)
                  : null,
              onTap: () {
                context.read<SettingsCubit>().setLanguage(lang);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tentang Patungan'),
        content: const Text(
          'Patungan v2.4.0\n\nAplikasi split bill & pencatatan pengeluaran bersama yang adil, transparan, dan mudah digunakan.\n\nTagline: Biar adil, nggak ribet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pusat Bantuan'),
        content: const Text(
          'Butuh bantuan? Hubungi tim support kami di cs@splitbill.id atau cek panduan pembagian tagihan di menu Profil.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }
}

