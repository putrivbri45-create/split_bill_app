import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/theme.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../expenses/data/category_repository.dart';

class TransactionFilterResult {
  final DateTimeRange? dateRange;
  final String category;

  const TransactionFilterResult({
    this.dateRange,
    this.category = 'Semua',
  });

  bool get hasActiveFilter => dateRange != null || category != 'Semua';
}

class FilterTransactionsScreen extends StatefulWidget {
  final DateTimeRange? initialDateRange;
  final String initialCategory;

  const FilterTransactionsScreen({
    super.key,
    this.initialDateRange,
    this.initialCategory = 'Semua',
  });

  @override
  State<FilterTransactionsScreen> createState() => _FilterTransactionsScreenState();
}

class _FilterTransactionsScreenState extends State<FilterTransactionsScreen> {
  DateTimeRange? _selectedRange;
  late String _selectedCategory;
  List<String> _categoryNames = [
    'Semua',
    'Makanan',
    'Transportasi',
    'Belanja',
    'Hiburan',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _selectedRange = widget.initialDateRange;
    _selectedCategory = widget.initialCategory;
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    CategoryRepository repo;
    try {
      repo = RepositoryProvider.of<CategoryRepository>(context);
    } catch (_) {
      repo = CategoryRepositoryImpl();
    }
    final list = await repo.getCategories();
    if (!mounted || list.isEmpty) return;
    setState(() {
      _categoryNames = ['Semua', ...list.map((c) => c.name)];
      if (!_categoryNames.contains(_selectedCategory)) {
        _categoryNames.add(_selectedCategory);
      }
    });
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _selectedRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      helpText: 'Pilih Rentang Tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      saveText: 'Terapkan',
    );
    if (picked != null && mounted) {
      setState(() => _selectedRange = picked);
    }
  }

  void _setQuickDays(int days) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days));
    setState(() {
      _selectedRange = DateTimeRange(start: start, end: end);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final rangeLabel = _selectedRange != null
        ? '${_formatDate(_selectedRange!.start)}  –  ${_formatDate(_selectedRange!.end)}'
        : 'Semua Tanggal (Ketuk untuk pilih)';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Filter Transaksi',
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
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rentang Tanggal',
                      style: AppText.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _pickDateRange,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedRange != null
                                ? AppColors.primaryContainer
                                : palette.cardBorder,
                          ),
                          boxShadow: AppShadows.card,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: palette.mintTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                rangeLabel,
                                style: AppText.bodyMedium.copyWith(
                                  color: _selectedRange != null
                                      ? palette.onSurface
                                      : palette.onSurfaceVariant,
                                  fontWeight: _selectedRange != null
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (_selectedRange != null)
                              IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => setState(() => _selectedRange = null),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildQuickDateChip('Hari Ini', () => _setQuickDays(0), palette),
                        _buildQuickDateChip('7 Hari Terakhir', () => _setQuickDays(7), palette),
                        _buildQuickDateChip('30 Hari Terakhir', () => _setQuickDays(30), palette),
                      ],
                    ),
                    const SizedBox(height: 28),

                    Text(
                      'Kategori',
                      style: AppText.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _categoryNames.map((cat) {
                        final isSelected = _selectedCategory.toLowerCase() == cat.toLowerCase();
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = cat),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primary : palette.card,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : palette.cardBorder,
                              ),
                              boxShadow: isSelected ? AppShadows.buttonGlow : null,
                            ),
                            child: Text(
                              cat,
                              style: AppText.labelLarge.copyWith(
                                color: isSelected ? Colors.white : palette.onSurface,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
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
                    text: 'Terapkan Filter',
                    onPressed: () {
                      Navigator.pop(
                        context,
                        TransactionFilterResult(
                          dateRange: _selectedRange,
                          category: _selectedCategory,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedRange = null;
                        _selectedCategory = 'Semua';
                      });
                      Navigator.pop(
                        context,
                        const TransactionFilterResult(),
                      );
                    },
                    child: Text(
                      'Reset Filter',
                      style: AppText.labelLarge.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickDateChip(String label, VoidCallback onTap, AppPalette palette) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.surfaceLow,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: palette.cardBorder),
        ),
        child: Text(
          label,
          style: AppText.labelSm.copyWith(
            color: palette.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

