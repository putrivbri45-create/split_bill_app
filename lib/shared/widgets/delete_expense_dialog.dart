import 'package:flutter/material.dart';
import '../../config/theme.dart';

/// Confirmation dialog for deleting an expense transaction,
/// matching reference design #3 ("Hapus transaksi ini?").
Future<bool> showDeleteExpenseDialog(
  BuildContext context, {
  String? transactionTitle,
}) async {
  final palette = context.palette;
  final isDark = context.isDark;

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF4A1818) : AppColors.errorContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.delete_outline_rounded,
              color: isDark ? const Color(0xFFFFB4AB) : AppColors.error,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Hapus transaksi ini?',
            style: AppText.headlineSm.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            transactionTitle != null && transactionTitle.isNotEmpty
                ? 'Transaksi "$transactionTitle" akan dihapus permanen. Data yang dihapus tidak dapat dikembalikan.'
                : 'Data yang dihapus tidak dapat dikembalikan.',
            style: AppText.bodyMedium.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    side: BorderSide(color: palette.cardBorder),
                    foregroundColor: palette.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  return result == true;
}

