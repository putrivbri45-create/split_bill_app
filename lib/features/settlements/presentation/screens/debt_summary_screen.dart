import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../config/theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../groups/domain/models/group_model.dart';
import '../../../groups/presentation/bloc/group_bloc.dart';
import '../../domain/models/settlement_model.dart';
import '../bloc/settlement_bloc.dart';

class DebtSummaryScreen extends StatelessWidget {
  final GroupModel group;

  const DebtSummaryScreen({super.key, required this.group});

  List<({String name, String? avatarUrl, double amount})> _buildDebtEntries(
    GroupModel activeGroup,
    List<SettlementModel> settlements,
  ) {
    final payingMembers = activeGroup.members.where((m) => m.shouldPay).toList();
    if (payingMembers.isNotEmpty) {
      return payingMembers
          .map((m) => (
                name: m.userName,
                avatarUrl: m.avatarUrl,
                amount: m.amountToPay,
              ))
          .toList();
    }

    final pending = settlements.where((s) => s.status != 'COMPLETED').toList();
    return pending
        .map((s) => (
              name: s.debtorName,
              avatarUrl: null,
              amount: s.amount,
            ))
        .toList();
  }

  String _formatWhatsAppSummary(
    GroupModel activeGroup,
    List<({String name, String? avatarUrl, double amount})> entries,
    double totalDebt,
    List<SettlementModel> settlements,
  ) {
    final buffer = StringBuffer();
    buffer.writeln('*Ringkasan Utang Patungan: ${activeGroup.name}*');
    buffer.writeln('Total Utang Bersama: ${CurrencyFormatter.format(totalDebt, withSpace: true)}');
    buffer.writeln('');
    buffer.writeln('*Rincian Utang:*');

    if (entries.isEmpty) {
      buffer.writeln('Semua tagihan sudah lunas!');
    } else {
      for (int i = 0; i < entries.length; i++) {
        final item = entries[i];
        buffer.writeln('${i + 1}. ${item.name}: ${CurrencyFormatter.format(item.amount, withSpace: true)}');
      }
    }

    final pending = settlements.where((s) => s.status != 'COMPLETED').toList();
    if (pending.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('*Rincian Pembayaran:*');
      for (final s in pending) {
        buffer.writeln('• ${s.debtorName} -> ${s.creditorName}: ${CurrencyFormatter.format(s.amount, withSpace: true)}');
      }
    }

    buffer.writeln('');
    buffer.writeln('Dikirim dari aplikasi Patungan — Biar adil, nggak ribet!');
    return buffer.toString();
  }

  Future<void> _copySummary(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ringkasan utang berhasil disalin ke clipboard!'),
          backgroundColor: AppColors.primaryContainer,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final groupState = context.watch<GroupBloc>().state;
    final activeGroup = (groupState is GroupLoaded)
        ? groupState.groups.firstWhere(
            (g) => g.id == group.id,
            orElse: () => group,
          )
        : group;

    final settlementState = context.watch<SettlementBloc>().state;
    final settlements = settlementState is SettlementLoaded
        ? settlementState.settlements
        : <SettlementModel>[];

    final entries = _buildDebtEntries(activeGroup, settlements);
    final totalDebt = entries.fold<double>(0.0, (sum, e) => sum + e.amount);
    final summaryText = _formatWhatsAppSummary(activeGroup, entries, totalDebt, settlements);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Ringkasan Utang',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mint Hero Card (reference #6)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: palette.mintTint,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.primaryContainer.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.account_balance_wallet_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Utang Bersama',
                                  style: AppText.bodyMedium.copyWith(
                                    color: palette.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  CurrencyFormatter.format(totalDebt, withSpace: true),
                                  style: AppText.amountDisplay.copyWith(
                                    color: palette.onSurface,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    Text(
                      'Rincian Utang',
                      style: AppText.headlineSm.copyWith(
                        fontWeight: FontWeight.w800,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (entries.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                size: 44, color: AppColors.primaryContainer),
                            const SizedBox(height: 10),
                            Text(
                              'Semua utang sudah lunas!',
                              style: AppText.titleMedium.copyWith(
                                color: palette.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.cardBorder),
                          boxShadow: AppShadows.card,
                        ),
                        child: Column(
                          children: List.generate(entries.length, (i) {
                            final item = entries[i];
                            return Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                  child: Row(
                                    children: [
                                      AppAvatar(
                                        imageSource: item.avatarUrl,
                                        fallbackName: item.name,
                                        size: 42,
                                        borderWidth: 1.5,
                                        borderColor: palette.cardBorder,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          style: AppText.titleMedium.copyWith(
                                            color: palette.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        CurrencyFormatter.format(item.amount, withSpace: true),
                                        style: AppText.titleMedium.copyWith(
                                          color: palette.onSurface,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (i < entries.length - 1)
                                  Divider(height: 1, indent: 72, color: palette.cardBorder),
                              ],
                            );
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: [
                  CustomButton(
                    text: 'Salin Ringkasan',
                    icon: Icons.copy_rounded,
                    onPressed: () => _copySummary(context, summaryText),
                  ),
                  const SizedBox(height: 10),
                  CustomButton(
                    text: 'Bagikan via WhatsApp',
                    icon: Icons.chat_outlined,
                    variant: ButtonVariant.outline,
                    onPressed: () {
                      SharePlus.instance.share(ShareParams(text: summaryText));
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

