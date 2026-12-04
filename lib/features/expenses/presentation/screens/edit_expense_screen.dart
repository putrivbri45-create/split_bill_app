import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/theme.dart';
import '../../../../core/algorithm/split_calculator.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../../shared/widgets/delete_expense_dialog.dart';
import '../../../groups/presentation/bloc/group_bloc.dart';
import '../../data/category_repository.dart';
import '../../domain/models/category_model.dart';
import '../../domain/models/expense_model.dart';
import '../bloc/expense_bloc.dart';
import 'expense_categories_screen.dart';

class EditExpenseScreen extends StatefulWidget {
  final ExpenseModel expense;

  const EditExpenseScreen({super.key, required this.expense});

  @override
  State<EditExpenseScreen> createState() => _EditExpenseScreenState();
}

class _EditExpenseScreenState extends State<EditExpenseScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late String _selectedCategory;
  List<ExpenseCategoryModel> _categories = [];
  bool _isSaving = false;

  CategoryRepository get _categoryRepo {
    try {
      return RepositoryProvider.of<CategoryRepository>(context);
    } catch (_) {
      return CategoryRepositoryImpl();
    }
  }

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.expense.title);
    _amountController = TextEditingController(
      text: widget.expense.totalAmount.round().toString(),
    );
    _noteController = TextEditingController(text: widget.expense.note ?? '');
    _selectedCategory = _normalizeCategory(widget.expense.category);
    _loadCategories();
  }

  String _normalizeCategory(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'makanan & minuman') return 'Makanan';
    if (lower == 'transport') return 'Transportasi';
    return raw.trim().isEmpty ? 'Makanan' : raw.trim();
  }

  Future<void> _loadCategories() async {
    final loaded = await _categoryRepo.getCategories();
    if (!mounted) return;
    setState(() {
      _categories = loaded;
      final exists = loaded.any(
        (c) => c.name.toLowerCase() == _selectedCategory.toLowerCase(),
      );
      if (!exists) {
        _categories = [
          ...loaded,
          ExpenseCategoryModel.resolve(_selectedCategory, loaded),
        ];
      } else {
        _selectedCategory = loaded
            .firstWhere((c) => c.name.toLowerCase() == _selectedCategory.toLowerCase())
            .name;
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  List<ExpenseSplitModel> _recalculateSplits(double newTotal) {
    final oldSplits = widget.expense.splits;
    if (oldSplits.isEmpty) return [];

    final participantIds = oldSplits.map((s) => s.userId).toList();
    final splitResult = SplitCalculator.calculate(
      method: SplitMethod.equal,
      participantIds: participantIds,
      subtotal: newTotal,
    );

    if (splitResult.isValid) {
      return oldSplits.map((s) {
        return s.copyWith(
          amountOwed: splitResult.shares[s.userId] ?? (newTotal / oldSplits.length),
        );
      }).toList();
    }

    final equalShare = newTotal / oldSplits.length;
    return oldSplits.map((s) => s.copyWith(amountOwed: equalShare)).toList();
  }

  void _saveChanges() {
    final title = _titleController.text.trim();
    final newAmount = CurrencyFormatter.parse(_amountController.text);

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama pengeluaran tidak boleh kosong')),
      );
      return;
    }

    if (newAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harus lebih dari 0')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final updatedSplits = (newAmount - widget.expense.totalAmount).abs() > 0.01
        ? _recalculateSplits(newAmount)
        : widget.expense.splits;

    final updatedExpense = widget.expense.copyWith(
      title: title,
      totalAmount: newAmount,
      category: _selectedCategory,
      note: _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
      splits: updatedSplits,
    );

    context.read<ExpenseBloc>().add(UpdateExpenseEvent(updatedExpense));
    context.read<GroupBloc>().add(LoadGroupsEvent());

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Perubahan pengeluaran berhasil disimpan'),
        backgroundColor: AppColors.primaryContainer,
      ),
    );
    Navigator.pop(context, updatedExpense);
  }

  Future<void> _deleteExpense() async {
    final confirmed = await showDeleteExpenseDialog(
      context,
      transactionTitle: widget.expense.title,
    );
    if (!confirmed || !mounted) return;

    context.read<ExpenseBloc>().add(DeleteExpenseEvent(widget.expense.id));
    context.read<GroupBloc>().add(LoadGroupsEvent());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Transaksi "${widget.expense.title}" dihapus')),
    );
    Navigator.pop(context, 'deleted');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeCategory = ExpenseCategoryModel.resolve(_selectedCategory, _categories);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Pengeluaran',
          style: AppText.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.onSurface,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
            tooltip: 'Hapus Transaksi',
            onPressed: _deleteExpense,
          ),
        ],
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
                    // Centered Category Icon with Edit Pencil Badge (reference #2)
                    Center(
                      child: GestureDetector(
                        onTap: () async {
                          final picked = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExpenseCategoriesScreen(
                                selectMode: true,
                                selectedCategoryName: _selectedCategory,
                              ),
                            ),
                          );
                          await _loadCategories();
                          if (picked != null && mounted) {
                            setState(() => _selectedCategory = picked);
                          }
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                color: palette.mintTint,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryContainer.withValues(alpha: 0.3),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                activeCategory.iconData,
                                size: 40,
                                color: AppColors.primary,
                              ),
                            ),
                            Positioned(
                              bottom: 2,
                              right: 2,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: palette.background, width: 2),
                                ),
                                child: const Icon(
                                  Icons.edit_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      'Nama Pengeluaran',
                      style: AppText.labelLarge.copyWith(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Makan Siang',
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text(
                      'Nominal',
                      style: AppText.labelLarge.copyWith(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      style: AppText.titleLarge.copyWith(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        prefixText: 'Rp ',
                        prefixStyle: AppText.titleLarge.copyWith(
                          color: palette.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                        hintText: '35000',
                      ),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Kategori',
                          style: AppText.labelLarge.copyWith(
                            color: palette.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await Navigator.push<String>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ExpenseCategoriesScreen(
                                  selectMode: true,
                                  selectedCategoryName: _selectedCategory,
                                ),
                              ),
                            );
                            await _loadCategories();
                            if (picked != null && mounted) {
                              setState(() => _selectedCategory = picked);
                            }
                          },
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                          label: const Text('Kelola Kategori'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(color: palette.outlineVariant),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _categories.any((c) => c.name == _selectedCategory)
                              ? _selectedCategory
                              : null,
                          isExpanded: true,
                          dropdownColor: palette.card,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          items: _categories.map((cat) {
                            return DropdownMenuItem<String>(
                              value: cat.name,
                              child: Row(
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: cat.color.withValues(alpha: 0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(cat.iconData, size: 16, color: cat.color),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    cat.name,
                                    style: AppText.bodyLarge.copyWith(
                                      color: palette.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedCategory = val);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text(
                      'Catatan (Opsional)',
                      style: AppText.labelLarge.copyWith(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Tambahkan catatan transaksi...',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: CustomButton(
                text: 'Simpan Perubahan',
                isLoading: _isSaving,
                onPressed: _saveChanges,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

