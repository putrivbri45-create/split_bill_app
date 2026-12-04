import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/database_service.dart';
import '../domain/models/category_model.dart';

abstract class CategoryRepository {
  Future<List<ExpenseCategoryModel>> getCategories();
  Future<ExpenseCategoryModel> addCategory({
    required String name,
    required String iconName,
    required int colorHex,
  });
  Future<void> deleteCategory(String id);
}

class CategoryRepositoryImpl implements CategoryRepository {
  final DatabaseService _db = DatabaseService.instance;
  final Uuid _uuid = const Uuid();

  static final List<ExpenseCategoryModel> _fallbackCategories = [
    const ExpenseCategoryModel(
      id: 'cat-makanan',
      name: 'Makanan',
      iconName: 'restaurant',
      colorHex: 0xFFEA580C,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-transportasi',
      name: 'Transportasi',
      iconName: 'directions_bus',
      colorHex: 0xFF0284C7,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-belanja',
      name: 'Belanja',
      iconName: 'shopping_bag',
      colorHex: 0xFFE11D48,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-hiburan',
      name: 'Hiburan',
      iconName: 'sports_esports',
      colorHex: 0xFF4F46E5,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-lainnya',
      name: 'Lainnya',
      iconName: 'more_horiz',
      colorHex: 0xFF0D9488,
      isDefault: true,
    ),
  ];

  @override
  Future<List<ExpenseCategoryModel>> getCategories() async {
    if (_db.isConfigured) {
      try {
        final rows = await _db.query(
          'SELECT id, name, icon_name, color_hex, is_default, created_at FROM expense_categories ORDER BY is_default DESC, created_at ASC;',
        );
        if (rows.isNotEmpty) {
          return rows.map((r) {
            return ExpenseCategoryModel(
              id: r[0].toString(),
              name: r[1].toString(),
              iconName: r[2]?.toString() ?? 'category',
              colorHex: int.tryParse(r[3]?.toString() ?? '') ?? 0xFF10B981,
              isDefault: r[4] == 1 || r[4] == true || r[4] == '1',
              createdAt: r[5] != null ? DateTime.tryParse(r[5].toString()) : null,
            );
          }).toList();
        }
      } catch (e) {
        debugPrint('Error loading categories: $e');
      }
    }
    return List.from(_fallbackCategories);
  }

  @override
  Future<ExpenseCategoryModel> addCategory({
    required String name,
    required String iconName,
    required int colorHex,
  }) async {
    final trimmed = name.trim();
    final id = 'cat-${_uuid.v4().substring(0, 8)}';
    final now = DateTime.now();

    final category = ExpenseCategoryModel(
      id: id,
      name: trimmed,
      iconName: iconName,
      colorHex: colorHex,
      isDefault: false,
      createdAt: now,
    );

    if (!_fallbackCategories.any((c) => c.name.toLowerCase() == trimmed.toLowerCase())) {
      _fallbackCategories.add(category);
    }

    if (_db.isConfigured) {
      try {
        await _db.executeParams(
          'INSERT OR IGNORE INTO expense_categories (id, name, icon_name, color_hex, is_default, created_at) VALUES (\$1, \$2, \$3, \$4, 0, \$5);',
          [id, trimmed, iconName, colorHex, now.toIso8601String()],
        );
      } catch (e) {
        debugPrint('Error inserting category: $e');
      }
    }

    return category;
  }

  @override
  Future<void> deleteCategory(String id) async {
    _fallbackCategories.removeWhere((c) => c.id == id && !c.isDefault);
    if (_db.isConfigured) {
      try {
        await _db.executeParams(
          'DELETE FROM expense_categories WHERE id = \$1 AND is_default = 0;',
          [id],
        );
      } catch (e) {
        debugPrint('Error deleting category: $e');
      }
    }
  }
}

