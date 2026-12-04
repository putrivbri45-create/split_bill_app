import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../config/theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../groups/domain/models/group_model.dart';
import '../../../groups/presentation/bloc/group_bloc.dart';
import '../../../notifications/data/notification_repository.dart';
import '../../../notifications/domain/models/notification_model.dart';
import '../../domain/models/settlement_model.dart';
import '../bloc/settlement_bloc.dart';

class _UnpaidMemberItem {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? phoneNumber;
  final double amount;
  final String creditorName;

  const _UnpaidMemberItem({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.phoneNumber,
    required this.amount,
    required this.creditorName,
  });
}

class PaymentReminderScreen extends StatefulWidget {
  final GroupModel group;

  const PaymentReminderScreen({super.key, required this.group});

  @override
  State<PaymentReminderScreen> createState() => _PaymentReminderScreenState();
}

class _PaymentReminderScreenState extends State<PaymentReminderScreen> {
  final Set<String> _selectedIds = {};
  bool _initializedSelection = false;

  List<_UnpaidMemberItem> _getUnpaidMembers(
    GroupModel activeGroup,
    List<SettlementModel> settlements,
  ) {
    final payingMembers = activeGroup.members.where((m) => m.shouldPay).toList();
    final creditors = activeGroup.members.where((m) => m.shouldReceive).toList();
    final defaultCreditor =
        creditors.isNotEmpty ? creditors.first.userName : 'Bendahara Grup';

    if (payingMembers.isNotEmpty) {
      return payingMembers
          .map((m) => _UnpaidMemberItem(
                id: m.userId,
                name: m.userName,
                avatarUrl: m.avatarUrl,
                phoneNumber: m.phoneNumber,
                amount: m.amountToPay,
                creditorName: defaultCreditor,
              ))
          .toList();
    }

    final pending = settlements.where((s) => s.status != 'COMPLETED').toList();
    return pending
        .map((s) => _UnpaidMemberItem(
              id: s.debtorId,
              name: s.debtorName,
              amount: s.amount,
              creditorName: s.creditorName,
            ))
        .toList();
  }

  Future<void> _sendReminders(
    GroupModel activeGroup,
    List<_UnpaidMemberItem> items,
  ) async {
    final targets = _selectedIds.isEmpty
        ? items
        : items.where((i) => _selectedIds.contains(i.id)).toList();

    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada anggota yang dipilih untuk diingatkan')),
      );
      return;
    }

    final notifRepo = NotificationRepositoryImpl();
    final buffer = StringBuffer();
    buffer.writeln('*Pengingat Pembayaran Patungan: ${activeGroup.name}*');
    buffer.writeln('');

    for (final item in targets) {
      final formatted = CurrencyFormatter.format(item.amount, withSpace: true);
      buffer.writeln('• Hai ${item.name}, mohon selesaikan tagihan sebesar $formatted ke ${item.creditorName} ya!');
      await notifRepo.addNotification(
        NotificationModel(
          id: 'notif-rem-${DateTime.now().millisecondsSinceEpoch}-${item.id}',
          title: 'Pengingat dikirim ke ${item.name}',
          description: '${activeGroup.name} • Belum dibayar',
          type: 'REMINDER',
          amount: item.amount,
          groupName: activeGroup.name,
          timestamp: DateTime.now(),
          isRead: false,
        ),
      );
    }

    buffer.writeln('');
    buffer.writeln('Terima kasih!');

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pengingat pembayaran dikirim ke ${targets.map((e) => e.name).join(', ')}',
        ),
        backgroundColor: AppColors.primaryContainer,
      ),
    );

    SharePlus.instance.share(ShareParams(text: buffer.toString()));
  }

  Future<void> _sendSingleReminder(
    GroupModel activeGroup,
    _UnpaidMemberItem item,
  ) async {
    final formatted = CurrencyFormatter.format(item.amount, withSpace: true);
    final message =
        'Hai ${item.name}, jangan lupa selesaikan tagihan split bill "${activeGroup.name}" sebesar $formatted ke ${item.creditorName} ya! Terima kasih.';

    await NotificationRepositoryImpl().addNotification(
      NotificationModel(
        id: 'notif-rem-${DateTime.now().millisecondsSinceEpoch}-${item.id}',
        title: 'Pengingat dikirim ke ${item.name}',
        description: '${activeGroup.name} • Belum dibayar',
        type: 'REMINDER',
        amount: item.amount,
        groupName: activeGroup.name,
        timestamp: DateTime.now(),
        isRead: false,
      ),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pengingat pembayaran dikirim ke ${item.name}'),
        backgroundColor: AppColors.primaryContainer,
      ),
    );
    SharePlus.instance.share(ShareParams(text: message));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDark;

    final groupState = context.watch<GroupBloc>().state;
    final activeGroup = (groupState is GroupLoaded)
        ? groupState.groups.firstWhere(
            (g) => g.id == widget.group.id,
            orElse: () => widget.group,
          )
        : widget.group;

    final settlementState = context.watch<SettlementBloc>().state;
    final settlements = settlementState is SettlementLoaded
        ? settlementState.settlements
        : <SettlementModel>[];

    final unpaid = _getUnpaidMembers(activeGroup, settlements);

    if (!_initializedSelection && unpaid.isNotEmpty) {
      _selectedIds.addAll(unpaid.map((e) => e.id));
      _initializedSelection = true;
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Pengingat Pembayaran',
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
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Anggota yang belum membayar:',
                      style: AppText.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (unpaid.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                size: 48, color: AppColors.primaryContainer),
                            const SizedBox(height: 12),
                            Text(
                              'Semua anggota sudah melunasi!',
                              style: AppText.titleMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: palette.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tidak ada tagihan yang perlu diingatkan di grup ini.',
                              style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      ...unpaid.map((item) {
                        final isSelected = _selectedIds.contains(item.id);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedIds.remove(item.id);
                              } else {
                                _selectedIds.add(item.id);
                              }
                            });
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryContainer
                                    : palette.cardBorder,
                                width: isSelected ? 1.5 : 1,
                              ),
                              boxShadow: AppShadows.card,
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isSelected,
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selectedIds.add(item.id);
                                      } else {
                                        _selectedIds.remove(item.id);
                                      }
                                    });
                                  },
                                ),
                                AppAvatar(
                                  imageSource: item.avatarUrl,
                                  fallbackName: item.name,
                                  size: 42,
                                  borderWidth: 1.5,
                                  borderColor: palette.cardBorder,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        style: AppText.titleMedium.copyWith(
                                          color: palette.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (item.phoneNumber != null &&
                                          item.phoneNumber!.isNotEmpty)
                                        Text(
                                          item.phoneNumber!,
                                          style: AppText.bodySm.copyWith(
                                            color: palette.onSurfaceVariant,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(item.amount, withSpace: true),
                                  style: AppText.titleMedium.copyWith(
                                    color: isDark
                                        ? const Color(0xFFFFB4AB)
                                        : AppColors.error,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    color: palette.outline,
                                  ),
                                  tooltip: 'Ingatkan ${item.name}',
                                  onPressed: () =>
                                      _sendSingleReminder(activeGroup, item),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
            if (unpaid.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: CustomButton(
                  text: 'Kirim Pengingat',
                  icon: Icons.send_rounded,
                  onPressed: () => _sendReminders(activeGroup, unpaid),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

