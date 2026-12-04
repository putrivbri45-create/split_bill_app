import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

class ExpenseCategoryModel extends Equatable {
  final String id;
  final String name;
  final String iconName;
  final int colorHex;
  final bool isDefault;
  final DateTime? createdAt;

  const ExpenseCategoryModel({
    required this.id,
    required this.name,
    this.iconName = 'category',
    this.colorHex = 0xFF10B981,
    this.isDefault = false,
    this.createdAt,
  });

  Color get color => Color(colorHex);

  IconData get iconData => iconFromName(iconName);

  ExpenseCategoryModel copyWith({
    String? id,
    String? name,
    String? iconName,
    int? colorHex,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return ExpenseCategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [id, name, iconName, colorHex, isDefault, createdAt];

  static const Map<String, IconData> availableIcons = {
    'restaurant': Icons.restaurant_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'sports_esports': Icons.sports_esports_rounded,
    'more_horiz': Icons.more_horiz_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'flight': Icons.flight_takeoff_rounded,
    'home': Icons.home_rounded,
    'medical_services': Icons.medical_services_rounded,
    'receipt': Icons.receipt_long_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'school': Icons.school_rounded,
  };

  static const List<int> availableColors = [
    0xFFEA580C, // Orange
    0xFF0284C7, // Blue
    0xFFE11D48, // Red/Rose
    0xFF4F46E5, // Indigo
    0xFF0D9488, // Teal
    0xFF059669, // Emerald
    0xFF9333EA, // Purple
    0xFFD97706, // Amber
  ];

  static IconData iconFromName(String iconName) {
    return availableIcons[iconName] ?? Icons.category_rounded;
  }

  static ExpenseCategoryModel resolve(
    String categoryName,
    List<ExpenseCategoryModel> categories,
  ) {
    final lower = categoryName.trim().toLowerCase();
    for (final cat in categories) {
      if (cat.name.toLowerCase() == lower) return cat;
    }
    if (lower.contains('makan') || lower.contains('minum') || lower.contains('kopi')) {
      return const ExpenseCategoryModel(
        id: 'cat-makanan',
        name: 'Makanan',
        iconName: 'restaurant',
        colorHex: 0xFFEA580C,
        isDefault: true,
      );
    }
    if (lower.contains('trans') || lower.contains('bensin') || lower.contains('parkir')) {
      return const ExpenseCategoryModel(
        id: 'cat-transportasi',
        name: 'Transportasi',
        iconName: 'directions_bus',
        colorHex: 0xFF0284C7,
        isDefault: true,
      );
    }
    if (lower.contains('belanj') || lower.contains('shop')) {
      return const ExpenseCategoryModel(
        id: 'cat-belanja',
        name: 'Belanja',
        iconName: 'shopping_bag',
        colorHex: 0xFFE11D48,
        isDefault: true,
      );
    }
    if (lower.contains('hibur') || lower.contains('game') || lower.contains('nonton')) {
      return const ExpenseCategoryModel(
        id: 'cat-hiburan',
        name: 'Hiburan',
        iconName: 'sports_esports',
        colorHex: 0xFF4F46E5,
        isDefault: true,
      );
    }
    if (lower.contains('libur') || lower.contains('akomodasi') || lower.contains('hotel')) {
      return const ExpenseCategoryModel(
        id: 'cat-akomodasi',
        name: 'Liburan',
        iconName: 'flight',
        colorHex: 0xFF0E7490,
        isDefault: true,
      );
    }
    return ExpenseCategoryModel(
      id: 'cat-lainnya',
      name: categoryName.isEmpty ? 'Lainnya' : categoryName,
      iconName: 'more_horiz',
      colorHex: 0xFF0D9488,
      isDefault: true,
    );
  }
}

