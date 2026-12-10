import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../config/theme.dart';
import '../../../../config/routes.dart';
import '../../../../core/firebase/firebase_service.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/expense_card.dart';
import '../../../../shared/widgets/delete_expense_dialog.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../expenses/domain/models/expense_model.dart';
import '../../../expenses/presentation/bloc/expense_bloc.dart';
import '../bloc/group_bloc.dart';
import '../../domain/models/contact_model.dart';
import '../../domain/models/group_model.dart';
import 'select_contacts_screen.dart';

class GroupDetailScreen extends StatefulWidget {
  final GroupModel group;

  const GroupDetailScreen({super.key, required this.group});

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  int _selectedTab = 1; // 0: Anggota, 1: Pengeluaran

  @override
  void initState() {
    super.initState();
    context.read<ExpenseBloc>().add(WatchGroupExpensesEvent(widget.group.id));
  }

  String _currentUserId(BuildContext context) {
    try {
      final authState = context.watch<AuthBloc>().state;
      if (authState is Authenticated) return authState.user.id;
    } catch (_) {}
    return 'user-putri-01';
  }

  Future<void> _confirmDeleteGroup() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF4A1818) : AppColors.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.delete_outline_rounded,
                color: isDark ? const Color(0xFFFFB4AB) : AppColors.error,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Hapus Grup?'),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus grup "${widget.group.name}"? Semua data pengeluaran dan anggota dalam grup ini akan dihapus permanen.',
          style: AppText.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Batal',
              style: AppText.labelLarge.copyWith(color: AppColors.onSurfaceVariant),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    context.read<GroupBloc>().add(DeleteGroupEvent(widget.group.id));
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Grup "${widget.group.name}" berhasil dihapus'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _openEditExpense(ExpenseModel expense) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.editExpense,
      arguments: expense,
    );
    if (mounted) {
      context.read<ExpenseBloc>().add(LoadGroupExpensesEvent(widget.group.id));
      context.read<GroupBloc>().add(LoadGroupsEvent());
    }
  }

  Future<void> _confirmDeleteExpense(ExpenseModel expense) async {
    final confirmed = await showDeleteExpenseDialog(
      context,
      transactionTitle: expense.title,
    );
    if (!confirmed || !mounted) return;

    context.read<ExpenseBloc>().add(
      DeleteExpenseEvent(expense.id, groupId: widget.group.id),
    );
    context.read<GroupBloc>().add(LoadGroupsEvent());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pengeluaran "${expense.title}" berhasil dihapus'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDark;
    final groupState = context.watch<GroupBloc>().state;
    final group = (groupState is GroupLoaded)
        ? groupState.groups.firstWhere(
            (g) => g.id == widget.group.id,
            orElse: () => widget.group,
          )
        : widget.group;
    final currentUid = _currentUserId(context);
    final expState = context.watch<ExpenseBloc>().state;
    final double totalPaidByMe = expState is ExpenseLoaded
        ? expState.expenses
            .where((e) => e.payerId == currentUid)
            .fold<double>(0.0, (sum, e) => sum + e.totalAmount)
        : 0.0;
    final myMember = group.members.where((m) => m.userId == currentUid).firstOrNull;
    final double myNet = myMember?.netBalance ??
        (group.userCredit > 0 ? group.userCredit : -group.userDebt);
    final bool iOwe = myNet < -0.001;
    final double rightCardAmount = iOwe ? -myNet : (myNet > 0.001 ? myNet : 0.0);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF6DF5E1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.restaurant_rounded, color: Color(0xFF006F64), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: AppText.headlineSm.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.onSurface,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${group.members.length} anggota',
                    style: AppText.bodySm.copyWith(
                      color: palette.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(
                  text: 'Yuk cek rincian split bill "${group.name}" di aplikasi Split Bill!\nTotal Pengeluaran: ${CurrencyFormatter.format(group.totalSpending)}',
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (value) {
              if (value == 'delete') {
                _confirmDeleteGroup();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: isDark ? const Color(0xFFFFB4AB) : AppColors.error,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Hapus Grup',
                      style: AppText.labelLarge.copyWith(
                        color: isDark ? const Color(0xFFFFB4AB) : AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Balance Summary Row
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: palette.cardBorder),
                              boxShadow: AppShadows.card,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.payments_outlined, size: 16, color: AppColors.primaryContainer),
                                    const SizedBox(width: 6),
                                    Text('Kamu bayar', style: AppText.bodySm.copyWith(fontSize: 11)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  CurrencyFormatter.format(totalPaidByMe),
                                  style: AppText.headlineSm.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF006C49),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text('Telah kamu talangi', style: AppText.bodySm.copyWith(fontSize: 11, color: palette.outline)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: palette.cardBorder),
                              boxShadow: AppShadows.card,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 16,
                                      color: iOwe ? AppColors.error : AppColors.primaryContainer,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      iOwe ? 'Kamu bayar' : 'Kamu terima',
                                      style: AppText.bodySm.copyWith(fontSize: 11),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  CurrencyFormatter.format(rightCardAmount),
                                  style: AppText.headlineSm.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: iOwe ? AppColors.error : const Color(0xFF10B981),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: iOwe ? AppColors.error : AppColors.primaryContainer,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      iOwe
                                          ? 'Utang belum lunas'
                                          : (rightCardAmount > 0 ? 'Piutang belum lunas' : 'Saldo seimbang'),
                                      style: AppText.bodySm.copyWith(fontSize: 10, color: palette.outline),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (group.inviteCode != null && group.inviteCode!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: palette.mintTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primaryContainer.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.key_rounded, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Kode Undangan Grup',
                                    style: AppText.bodySm.copyWith(
                                      fontSize: 10,
                                      color: palette.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    group.inviteCode!,
                                    style: AppText.titleMedium.copyWith(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Salin Kode',
                              icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.primary),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: group.inviteCode!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Kode "${group.inviteCode}" disalin!'),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Bagikan Kode',
                              icon: const Icon(Icons.share_rounded, size: 18, color: AppColors.primary),
                              onPressed: () {
                                SharePlus.instance.share(
                                  ShareParams(
                                    text: 'Yuk gabung ke grup "${group.name}" di aplikasi Patungan!\nGunakan kode undangan: ${group.inviteCode}',
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Anggota Avatar Circles Row
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Anggota Grup (${group.members.length})',
                                style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w700, color: palette.onSurface),
                              ),
                              GestureDetector(
                                onTap: () => setState(() => _selectedTab = 0),
                                child: Text(
                                  'Kelola >',
                                  style: AppText.labelSm.copyWith(
                                    color: isDark ? AppColors.primaryFixed : AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: group.members.map((m) {
                                final trimmedName = m.userName.trim();
                                final initial = trimmedName.isNotEmpty
                                    ? trimmedName
                                        .substring(
                                          0,
                                          trimmedName.length >= 2 ? 2 : 1,
                                        )
                                        .toUpperCase()
                                    : 'M';
                                final isHost = m.role == 'admin';
                                final isUser = m.userId == currentUid;

                                return Padding(
                                  padding: const EdgeInsets.only(right: 16),
                                  child: Column(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: isUser
                                              ? const Color(0xFFD1FAE5)
                                              : (isHost ? const Color(0xFFCFFAFE) : palette.surfaceLow),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isUser ? AppColors.primaryContainer : palette.cardBorder,
                                            width: isUser ? 2 : 1,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          initial,
                                          style: TextStyle(
                                            color: isUser ? AppColors.primary : palette.onSurface,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (isHost)
                                        Positioned(
                                          bottom: -4,
                                          right: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text('Host', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                                          ),
                                        )
                                      else if (isUser)
                                        Positioned(
                                          bottom: -4,
                                          right: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryContainer,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text('Kamu', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    m.userName.split(' ').first,
                                    style: AppText.labelSm.copyWith(
                                      color: palette.onSurface,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Segmented Tabs: Anggota | Pengeluaran
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurfaceContainerLow : AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedTab = 0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 0 ? AppColors.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Anggota (${group.members.length})',
                                  style: AppText.labelLarge.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: _selectedTab == 0 ? Colors.white : palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedTab = 1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 1 ? AppColors.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Pengeluaran (${group.expenseCount})',
                                  style: AppText.labelLarge.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: _selectedTab == 1 ? Colors.white : palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (_selectedTab == 1) ...[
                      // Total Pengeluaran Banner
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: const Color(0xFF006C49),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppShadows.badge,
                        ),
                        child: BlocBuilder<ExpenseBloc, ExpenseState>(
                          builder: (context, expState) {
                            final double currentTotal = expState is ExpenseLoaded
                                ? expState.totalGroupSpending
                                : group.totalSpending;
                            final int currentCount = expState is ExpenseLoaded
                                ? expState.expenses.length
                                : group.expenseCount;

                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Total Pengeluaran Grup',
                                      style: AppText.bodySm.copyWith(
                                        color: Colors.white.withOpacity(0.85),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      CurrencyFormatter.format(currentTotal),
                                      style: AppText.headlineLarge.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 24,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.receipt_outlined, color: Colors.white, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$currentCount Transaksi',
                                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Expenses List
                      BlocBuilder<ExpenseBloc, ExpenseState>(
                        builder: (context, state) {
                          if (state is ExpenseLoading) {
                            return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
                          }

                          if (state is ExpenseLoaded) {
                            final list = state.expenses;
                            if (list.isEmpty) {
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: palette.card,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: palette.cardBorder),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.receipt_long_outlined, size: 40, color: palette.outline),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Belum ada pengeluaran di grup ini',
                                      style: AppText.bodyMedium.copyWith(color: palette.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return Column(
                              children: list.map((e) {
                                return ExpenseCard(
                                  expense: e,
                                  onEdit: () => _openEditExpense(e),
                                  onDelete: () => _confirmDeleteExpense(e),
                                );
                              }).toList(),
                            );
                          }

                          return const SizedBox.shrink();
                        },
                      ),
                    ] else ...[
                      // Members Tab Detail
                      // Summary Balance Card
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF132338) : const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark ? const Color(0xFF1E3A5F) : const Color(0xFFBBF7D0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Harus Diterima',
                                    style: AppText.labelSm.copyWith(
                                      color: const Color(0xFF10B981),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    CurrencyFormatter.format(group.totalToReceive),
                                    style: AppText.titleMedium.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              height: 36,
                              width: 1,
                              color: isDark ? const Color(0xFF1E3A5F) : const Color(0xFFBBF7D0),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Harus Dibayar',
                                    style: AppText.labelSm.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    CurrencyFormatter.format(group.totalToPay),
                                    style: AppText.titleMedium.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      ...group.members.map((m) {
                        final Color balanceColor = m.shouldReceive
                            ? const Color(0xFF10B981)
                            : (m.shouldPay ? AppColors.error : palette.onSurfaceVariant);
                        final String balanceText = m.shouldReceive
                            ? '+${CurrencyFormatter.format(m.amountToReceive)}'
                            : (m.shouldPay ? '-${CurrencyFormatter.format(m.amountToPay)}' : 'Rp0');

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.secondaryContainer.withOpacity(0.6),
                                child: Text(
                                  m.userName.isNotEmpty ? m.userName[0].toUpperCase() : 'M',
                                  style: const TextStyle(color: AppColors.onSecondaryContainer, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m.userName, style: AppText.titleMedium.copyWith(fontWeight: FontWeight.bold, color: palette.onSurface)),
                                    Text(m.phoneNumber ?? 'Anggota grup', style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    balanceText,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: balanceColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    m.balanceTypeLabel,
                                    style: AppText.labelSm.copyWith(
                                      color: balanceColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                      if (FirebaseService.instance.isFirebaseActive) ...[
                        OutlinedButton.icon(
                          onPressed: () async {
                            final queryCtrl = TextEditingController();
                            final messenger = ScaffoldMessenger.of(context);
                            final groupBloc = context.read<GroupBloc>();
                            final authRepo = RepositoryProvider.of<AuthRepository>(context);
                            final identifier = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Undang User Terdaftar'),
                                content: TextField(
                                  controller: queryCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Email atau No. HP',
                                    hintText: 'teman@email.com',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Batal'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx, queryCtrl.text.trim()),
                                    child: const Text('Undang'),
                                  ),
                                ],
                              ),
                            );
                            if (identifier == null || identifier.isEmpty || !mounted) return;
                            final found = await authRepo.findUserByIdentifier(identifier);
                            if (!mounted) return;
                            if (found == null) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('Akun "$identifier" tidak ditemukan.')),
                              );
                              return;
                            }
                            if (group.members.any((m) => m.userId == found.id)) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('${found.fullName} sudah menjadi anggota grup.')),
                              );
                              return;
                            }
                            groupBloc.add(
                              AddGroupMembersEvent(
                                groupId: group.id,
                                members: [
                                  GroupMemberModel(
                                    id: '',
                                    groupId: group.id,
                                    userId: found.id,
                                    userName: found.fullName,
                                    phoneNumber: found.phoneNumber,
                                    avatarUrl: found.avatarUrl,
                                  ),
                                ],
                              ),
                            );
                            messenger.showSnackBar(
                              SnackBar(content: Text('${found.fullName} ditambahkan ke grup!')),
                            );
                          },
                          icon: const Icon(Icons.alternate_email_rounded, size: 18),
                          label: const Text('Undang Akun via Email / No. HP'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      OutlinedButton.icon(
                        onPressed: () async {
                          final groupBloc = context.read<GroupBloc>();
                          final messenger = ScaffoldMessenger.of(context);
                          final existingPhones = group.members
                              .map((m) => m.phoneNumber ?? '')
                              .where((p) => p.isNotEmpty)
                              .toSet();
                          final picked = await Navigator.push<List<ContactModel>>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SelectContactsScreen(
                                alreadySelectedPhones: existingPhones,
                              ),
                            ),
                          );
                          if (picked != null && picked.isNotEmpty && mounted) {
                            final newMembers = <GroupMemberModel>[];
                            for (final c in picked) {
                              final exists = group.members.any((m) =>
                                  (m.phoneNumber != null &&
                                      m.phoneNumber == c.phoneNumber) ||
                                  m.userName.toLowerCase() == c.name.toLowerCase());
                              if (!exists) {
                                newMembers.add(GroupMemberModel(
                                  id: '',
                                  groupId: group.id,
                                  userId: 'user-${c.id}',
                                  userName: c.name,
                                  phoneNumber: c.phoneNumber,
                                ));
                              }
                            }
                            if (newMembers.isNotEmpty) {
                              groupBloc.add(
                                AddGroupMembersEvent(
                                  groupId: group.id,
                                  members: newMembers,
                                ),
                              );
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${newMembers.length} kontak ditambahkan ke grup',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                        label: const Text('Import Anggota dari Kontak'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.debtSummary,
                                  arguments: group,
                                );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text('Ringkasan Utang'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.paymentReminder,
                                  arguments: group,
                                );
                              },
                              icon: const Icon(Icons.send_rounded, size: 16),
                              label: const Text('Pengingat Bayar'),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Actions
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: palette.card,
                border: Border(top: BorderSide(color: palette.cardBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.splitSummary,
                          arguments: group,
                        );
                      },
                      icon: const Icon(Icons.account_balance_outlined, size: 18),
                      label: const Text('Selesaikan Tagihan (Settle Up)'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        side: BorderSide(color: palette.cardBorder),
                        foregroundColor: isDark ? AppColors.primaryFixed : AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FloatingActionButton(
                    onPressed: () async {
                      await Navigator.pushNamed(
                        context,
                        AppRoutes.addExpense,
                        arguments: group,
                      );
                      if (context.mounted) {
                        context.read<ExpenseBloc>().add(LoadGroupExpensesEvent(widget.group.id));
                        context.read<GroupBloc>().add(LoadGroupsEvent());
                      }
                    },
                    backgroundColor: AppColors.primaryContainer,
                    child: const Icon(Icons.add, color: Colors.white, size: 28),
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
