import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/theme.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../data/category_repository.dart';
import '../../domain/models/category_model.dart';

class ExpenseCategoriesScreen extends StatefulWidget {
  final bool selectMode;
  final String? selectedCategoryName;

  const ExpenseCategoriesScreen({
    super.key,
    this.selectMode = false,
    this.selectedCategoryName,
  });

  @override
  State<ExpenseCategoriesScreen> createState() => _ExpenseCategoriesScreenState();
}

class _ExpenseCategoriesScreenState extends State<ExpenseCategoriesScreen> {
  List<ExpenseCategoryModel> _categories = [];
  bool _isLoading = true;

  CategoryRepository get _repo {
    try {
      return RepositoryProvider.of<CategoryRepository>(context);
    } catch (_) {
      return CategoryRepositoryImpl();
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final list = await _repo.getCategories();
    if (mounted) {
      setState(() {
        _categories = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _showAddCategoryDialog() async {
    final nameCtrl = TextEditingController();
    String selectedIcon = 'restaurant';
    int selectedColor = ExpenseCategoryModel.availableColors.first;

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final palette = ctx.palette;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border.all(color: palette.cardBorder),
                ),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: palette.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tambah Kategori Baru',
                        style: AppText.headlineSm.copyWith(
                          fontWeight: FontWeight.w800,
                          color: palette.onSurface,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: nameCtrl,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nama Kategori',
                          hintText: 'Contoh: Kopi & Nongkrong',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Pilih Ikon',
                        style: AppText.labelMedium.copyWith(color: palette.onSurface),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: ExpenseCategoryModel.availableIcons.entries.map((entry) {
                          final isSelected = selectedIcon == entry.key;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedIcon = entry.key),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Color(selectedColor).withValues(alpha: 0.18)
                                    : palette.surfaceLow,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected ? Color(selectedColor) : palette.cardBorder,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Icon(
                                entry.value,
                                size: 20,
                                color: isSelected ? Color(selectedColor) : palette.onSurfaceVariant,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Pilih Warna',
                        style: AppText.labelMedium.copyWith(color: palette.onSurface),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: ExpenseCategoryModel.availableColors.map((hex) {
                          final isSelected = selectedColor == hex;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedColor = hex),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: isSelected
                                    ? Border.all(color: palette.onSurface, width: 2.5)
                                    : null,
                              ),
                              child: isSelected
                                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                      CustomButton(
                        text: 'Simpan Kategori',
                        icon: Icons.check_circle_outline_rounded,
                        onPressed: () async {
                          final name = nameCtrl.text.trim();
                          if (name.isEmpty) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('Nama kategori tidak boleh kosong')),
                            );
                            return;
                          }
                          final exists = _categories.any(
                            (c) => c.name.toLowerCase() == name.toLowerCase(),
                          );
                          if (exists) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('Kategori sudah ada')),
                            );
                            return;
                          }
                          await _repo.addCategory(
                            name: name,
                            iconName: selectedIcon,
                            colorHex: selectedColor,
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (added == true) {
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kategori baru berhasil ditambahkan')),
        );
      }
    }
  }

  Future<void> _confirmDeleteCategory(ExpenseCategoryModel cat) async {
    if (cat.isDefault) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori?'),
        content: Text('Hapus kategori "${cat.name}" dari daftar kategori?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _repo.deleteCategory(cat.id);
      await _loadCategories();
    }
  }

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
          'Kategori Pengeluaran',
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
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      itemCount: _categories.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isSelected = widget.selectedCategoryName?.toLowerCase() ==
                            cat.name.toLowerCase();

                        return InkWell(
                          onTap: () {
                            if (widget.selectMode) {
                              Navigator.pop(context, cat.name);
                            } else if (!cat.isDefault) {
                              _confirmDeleteCategory(cat);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Kategori "${cat.name}" siap dipakai saat mencatat pengeluaran'),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            }
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected ? AppColors.primaryContainer : palette.cardBorder,
                                width: isSelected ? 1.6 : 1,
                              ),
                              boxShadow: AppShadows.card,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: cat.color.withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(cat.iconData, color: cat.color, size: 22),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cat.name,
                                        style: AppText.titleMedium.copyWith(
                                          color: palette.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (!cat.isDefault)
                                        Text(
                                          'Kategori kustom • Ketuk untuk hapus',
                                          style: AppText.bodySm.copyWith(
                                            fontSize: 11,
                                            color: palette.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(Icons.check_circle_rounded, color: AppColors.primaryContainer)
                                else if (!cat.isDefault && !widget.selectMode)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                                    onPressed: () => _confirmDeleteCategory(cat),
                                  )
                                else
                                  Icon(Icons.chevron_right_rounded, color: palette.outline),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: CustomButton(
                text: 'Tambah Kategori',
                icon: Icons.add_rounded,
                onPressed: _showAddCategoryDialog,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

