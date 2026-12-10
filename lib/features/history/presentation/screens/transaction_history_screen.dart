import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/routes.dart';
import '../../../../config/theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/delete_expense_dialog.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../expenses/data/category_repository.dart';
import '../../../expenses/data/expense_repository.dart';
import '../../../expenses/domain/models/category_model.dart';
import '../../../expenses/domain/models/expense_model.dart';
import '../../../expenses/presentation/bloc/expense_bloc.dart';
import '../../../groups/presentation/bloc/group_bloc.dart';
import '../../../settlements/data/settlement_repository.dart';
import '../../../settlements/presentation/bloc/settlement_bloc.dart';
import 'filter_transactions_screen.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() => _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'Semua';
  String _selectedCategoryFilter = 'Semua';
  DateTimeRange? _selectedDateRange;
  bool _isLoading = true;
  List<Map<String, dynamic>> _transactions = [];
  List<ExpenseCategoryModel> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final expenseRepo = RepositoryProvider.of<ExpenseRepository>(context);
      final settlementRepo = RepositoryProvider.of<SettlementRepository>(context);
      CategoryRepository categoryRepo;
      try {
        categoryRepo = RepositoryProvider.of<CategoryRepository>(context);
      } catch (_) {
        categoryRepo = CategoryRepositoryImpl();
      }
      AuthState? authState;
      try {
        authState = context.read<AuthBloc>().state;
      } catch (_) {}

      final expenses = await expenseRepo.getAllExpenses();
      final settlements = await settlementRepo.getAllSettlements();
      final categories = await categoryRepo.getCategories();

      final List<Map<String, dynamic>> list = [];

      final currentUser = authState is Authenticated ? authState.user : null;
      final currentUserId = currentUser?.id ?? 'user-putri-01';
      final currentUserName = currentUser?.fullName.toLowerCase() ?? 'putri';

      for (final e in expenses) {
        final resolvedCat = ExpenseCategoryModel.resolve(e.category, categories);
        final isPayerMe = e.payerId == currentUserId ||
            (currentUser == null && e.payerName.toLowerCase().contains('putri')) ||
            (currentUser != null && e.payerName.toLowerCase() == currentUserName);
        final badge = isPayerMe
            ? 'Kamu bayar ${CurrencyFormatter.format(e.totalAmount)}'
            : 'Dibayar oleh ${e.payerName}';

        list.add({
          'id': e.id,
          'title': e.title,
          'subtitle': '${e.category} • ${_formatDateTime(e.expenseDate)}',
          'badge': badge,
          'amount': -e.totalAmount,
          'isExpense': true,
          'category': e.category,
          'icon': resolvedCat.iconData,
          'iconColor': resolvedCat.color,
          'date': e.expenseDate,
          'expenseModel': e,
        });
      }

      for (final s in settlements) {
        list.add({
          'id': s.id,
          'title': 'Pelunasan dari ${s.debtorName}',
          'subtitle': 'Kepada ${s.creditorName} • ${_formatDateTime(s.settledAt)}',
          'badge': s.status == 'COMPLETED'
              ? 'Lunas (${s.method ?? "Transfer"})'
              : 'Menunggu Pelunasan',
          'amount': s.amount,
          'isExpense': false,
          'category': 'pelunasan',
          'icon': Icons.payments_rounded,
          'iconColor': AppColors.travelAccent,
          'date': s.settledAt,
        });
      }

      list.sort((a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

      if (mounted) {
        setState(() {
          _transactions = list;
          _categories = categories;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final minuteStr = dt.minute.toString().padLeft(2, '0');
    final hourStr = dt.hour.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hourStr:$minuteStr';
  }

  String _formatMonthYear(DateTime dt) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return '${months[dt.month - 1]} ${dt.year}';
  }

  String _formatShortDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  bool _matchesCategoryFilter(Map<String, dynamic> tx) {
    if (_selectedCategoryFilter == 'Semua') return true;
    final filterLower = _selectedCategoryFilter.toLowerCase();
    final txCat = (tx['category'] as String).toLowerCase();
    if (txCat == filterLower) return true;
    if (filterLower == 'makanan' && txCat.contains('makan')) return true;
    if (filterLower == 'transportasi' && txCat.contains('trans')) return true;
    if (filterLower == 'belanja' && txCat.contains('belanj')) return true;
    if (filterLower == 'hiburan' && txCat.contains('hibur')) return true;
    final resolvedTx = ExpenseCategoryModel.resolve(txCat, _categories);
    return resolvedTx.name.toLowerCase() == filterLower;
  }

  List<Map<String, dynamic>> _getFilteredTransactions() {
    final query = _searchController.text.trim().toLowerCase();
    return _transactions.where((tx) {
      if (query.isNotEmpty) {
        final title = (tx['title'] as String).toLowerCase();
        final subtitle = (tx['subtitle'] as String).toLowerCase();
        final badge = (tx['badge'] as String).toLowerCase();
        if (!title.contains(query) &&
            !subtitle.contains(query) &&
            !badge.contains(query)) {
          return false;
        }
      }

      if (_selectedFilter == 'Pengeluaran' && tx['isExpense'] != true) {
        return false;
      }
      if (_selectedFilter == 'Pelunasan' && tx['isExpense'] == true) {
        return false;
      }

      if (!_matchesCategoryFilter(tx)) {
        return false;
      }

      if (_selectedDateRange != null) {
        final dt = tx['date'] as DateTime;
        final start = DateTime(
          _selectedDateRange!.start.year,
          _selectedDateRange!.start.month,
          _selectedDateRange!.start.day,
        );
        final end = DateTime(
          _selectedDateRange!.end.year,
          _selectedDateRange!.end.month,
          _selectedDateRange!.end.day,
          23,
          59,
          59,
        );
        if (dt.isBefore(start) || dt.isAfter(end)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _openFilterScreen() async {
    final result = await Navigator.push<TransactionFilterResult>(
      context,
      MaterialPageRoute(
        builder: (_) => FilterTransactionsScreen(
          initialDateRange: _selectedDateRange,
          initialCategory: _selectedCategoryFilter,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedDateRange = result.dateRange;
        _selectedCategoryFilter = result.category;
      });
    }
  }

  Future<void> _openEditExpense(ExpenseModel expense) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.editExpense,
      arguments: expense,
    );
    await _loadData();
  }

  Future<void> _confirmDeleteExpense(ExpenseModel expense) async {
    final confirmed = await showDeleteExpenseDialog(
      context,
      transactionTitle: expense.title,
    );
    if (!confirmed || !mounted) return;

    context.read<ExpenseBloc>().add(DeleteExpenseEvent(expense.id));
    context.read<GroupBloc>().add(LoadGroupsEvent());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Transaksi "${expense.title}" berhasil dihapus'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await Future.delayed(const Duration(milliseconds: 120));
    if (mounted) await _loadData();
  }

  void _showExpenseActions(ExpenseModel expense) {
    final palette = context.palette;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: palette.cardBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                expense.title,
                style: AppText.headlineSm.copyWith(
                  color: palette.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${expense.category} • ${CurrencyFormatter.format(expense.totalAmount)}',
                style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: palette.mintTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.edit_outlined, color: AppColors.primary),
                ),
                title: const Text('Edit Pengeluaran'),
                subtitle: const Text('Ubah nama, nominal, atau kategori'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(ctx);
                  _openEditExpense(expense);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: palette.errorTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                ),
                title: const Text(
                  'Hapus Pengeluaran',
                  style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Hapus transaksi yang salah dicatat'),
                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.error),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDeleteExpense(expense);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDark;

    final filtered = _getFilteredTransactions();
    final hasAdvancedFilter =
        _selectedDateRange != null || _selectedCategoryFilter != 'Semua';

    double totalExpense = 0.0;
    double totalIncome = 0.0;
    for (final tx in filtered) {
      final amount = tx['amount'] as double;
      if (tx['isExpense'] == true) {
        totalExpense += amount.abs();
      } else {
        totalIncome += amount;
      }
    }

    // Group filtered items by Month & Year
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final tx in filtered) {
      final key = _formatMonthYear(tx['date'] as DateTime);
      grouped.putIfAbsent(key, () => []).add(tx);
    }

    return MultiBlocListener(
      listeners: [
        BlocListener<ExpenseBloc, ExpenseState>(
          listener: (_, state) {
            if (state is ExpenseLoaded) {
              _loadData();
            }
          },
        ),
        BlocListener<SettlementBloc, SettlementState>(
          listener: (_, state) {
            if (state is SettlementLoaded) {
              _loadData();
            }
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Riwayat Transaksi',
            style: AppText.headlineSm.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.onSurface,
            ),
          ),
          actions: [
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: _openFilterScreen,
                  tooltip: 'Filter Transaksi',
                ),
                if (hasAdvancedFilter)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadData,
              tooltip: 'Perbarui Data',
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Bar + Filter Button
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Cari nama pengeluaran...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: _openFilterScreen,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: hasAdvancedFilter
                                ? AppColors.primaryContainer
                                : palette.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: hasAdvancedFilter
                                  ? AppColors.primaryContainer
                                  : palette.outlineVariant,
                            ),
                          ),
                          child: Icon(
                            Icons.filter_list_rounded,
                            color: hasAdvancedFilter ? Colors.white : palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('Semua', palette),
                        const SizedBox(width: 8),
                        _buildFilterChip('Pengeluaran', palette),
                        const SizedBox(width: 8),
                        _buildFilterChip('Pelunasan', palette),
                      ],
                    ),
                  ),

                  if (hasAdvancedFilter) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_selectedDateRange != null)
                          InputChip(
                            avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                            label: Text(
                              '${_formatShortDate(_selectedDateRange!.start)} - ${_formatShortDate(_selectedDateRange!.end)}',
                              style: AppText.labelSm,
                            ),
                            onDeleted: () => setState(() => _selectedDateRange = null),
                          ),
                        if (_selectedCategoryFilter != 'Semua')
                          InputChip(
                            avatar: const Icon(Icons.category_rounded, size: 14),
                            label: Text(
                              _selectedCategoryFilter,
                              style: AppText.labelSm,
                            ),
                            onDeleted: () =>
                                setState(() => _selectedCategoryFilter = 'Semua'),
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Summary Cards Row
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
                                  const Icon(Icons.north_east_rounded,
                                      size: 14, color: AppColors.error),
                                  const SizedBox(width: 4),
                                  Text('Total Pengeluaran',
                                      style: AppText.bodySm.copyWith(fontSize: 11)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '-${CurrencyFormatter.format(totalExpense)}',
                                style: AppText.headlineSm.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? const Color(0xFFFFB4AB)
                                      : const Color(0xFFC53030),
                                ),
                              ),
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
                                  const Icon(Icons.check_rounded,
                                      size: 14, color: Color(0xFF10B981)),
                                  const SizedBox(width: 4),
                                  Text('Diterima / Lunas',
                                      style: AppText.bodySm.copyWith(fontSize: 11)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '+${CurrencyFormatter.format(totalIncome)}',
                                style: AppText.headlineSm.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  if (_isLoading) ...[
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  ] else if (filtered.isEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 48, color: palette.outline),
                          const SizedBox(height: 12),
                          Text(
                            'Belum ada transaksi yang cocok',
                            style: AppText.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: palette.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hasAdvancedFilter || _searchController.text.isNotEmpty
                                ? 'Coba ubah kata kunci pencarian atau reset filter Anda.'
                                : 'Catat pengeluaran baru untuk melihat riwayat patungan.',
                            style: AppText.bodySm.copyWith(color: palette.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    for (final entry in grouped.entries) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            entry.key,
                            style: AppText.headlineSm.copyWith(
                              fontWeight: FontWeight.w800,
                              color: palette.onSurface,
                              fontSize: 16,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: palette.surfaceLow,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              '${entry.value.length} transaksi',
                              style: AppText.labelSm.copyWith(
                                  fontSize: 10, color: palette.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...entry.value.map((tx) => _buildTransactionCard(tx, palette, isDark)),
                      const SizedBox(height: 20),
                    ],
                  ],

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, AppPalette palette) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryContainer : palette.surfaceLow,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: AppText.labelSm.copyWith(
                color: isSelected ? Colors.white : palette.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 4),
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
      Map<String, dynamic> tx, AppPalette palette, bool isDark) {
    final isExpense = tx['isExpense'] as bool;
    final amount = tx['amount'] as double;
    final formattedAmount = amount > 0
        ? '+${CurrencyFormatter.format(amount)}'
        : '-${CurrencyFormatter.format(-amount)}';
    final expenseModel = tx['expenseModel'] as ExpenseModel?;
    final iconColor = (tx['iconColor'] as Color?) ?? AppColors.foodAccent;

    return GestureDetector(
      onTap: expenseModel != null ? () => _showExpenseActions(expenseModel) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.cardBorder),
          boxShadow: AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isExpense ? const Color(0xFFE53E3E) : const Color(0xFF10B981),
                  width: 4,
                ),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    tx['icon'] as IconData,
                    color: iconColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx['title'] as String,
                        style: AppText.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tx['subtitle'] as String,
                        style: AppText.bodySm.copyWith(
                            color: palette.onSurfaceVariant, fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF122C23) : const Color(0xFFE6FFFA),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          tx['badge'] as String,
                          style: AppText.labelSm.copyWith(
                            fontSize: 10,
                            color: isDark ? AppColors.primaryFixed : const Color(0xFF006C49),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formattedAmount,
                      style: AppText.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isExpense
                            ? (isDark ? const Color(0xFFFFB4AB) : const Color(0xFFC53030))
                            : const Color(0xFF10B981),
                      ),
                    ),
                    if (expenseModel != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => _openEditExpense(expenseModel),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: isDark ? AppColors.primaryFixed : AppColors.primary,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _confirmDeleteExpense(expenseModel),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: isDark ? const Color(0xFFFFB4AB) : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
