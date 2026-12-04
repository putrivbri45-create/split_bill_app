import 'package:flutter/material.dart';
import '../../config/theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../features/expenses/domain/models/category_model.dart';
import '../../features/expenses/domain/models/expense_model.dart';

class ExpenseCard extends StatelessWidget {
  final ExpenseModel expense;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ExpenseCard({
    super.key,
    required this.expense,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDark;

    final resolved = ExpenseCategoryModel.resolve(expense.category, const []);
    final IconData icon = resolved.iconData;
    final Color iconColor = resolved.color;
    final Color iconBg = iconColor.withValues(alpha: isDark ? 0.22 : 0.12);

    final perPerson = expense.splits.isNotEmpty
        ? expense.totalAmount / expense.splits.length
        : expense.totalAmount;

    return GestureDetector(
      onTap: onTap ?? onEdit,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.cardBorder, width: 1.2),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    style: AppText.headlineSm.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.onSurface,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dibayar oleh ${expense.payerName}  •  Hari ini',
                    style: AppText.bodySm.copyWith(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Participants badge row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: palette.surfaceLow,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.group_outlined, size: 12, color: palette.outline),
                            const SizedBox(width: 4),
                            Text(
                              '${expense.splits.length} orang',
                              style: AppText.labelSm.copyWith(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Member bubbles A B C D
                      ...expense.splits.take(4).map((s) {
                        final initial = s.userName.isNotEmpty ? s.userName[0].toUpperCase() : 'M';
                        return Container(
                          margin: const EdgeInsets.only(right: 3),
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer.withOpacity(0.6),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: AppColors.onSecondaryContainer,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  CurrencyFormatter.format(expense.totalAmount),
                  style: AppText.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${CurrencyFormatter.format(perPerson)}/org',
                  style: AppText.bodySm.copyWith(
                    color: palette.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                if (onEdit != null || onDelete != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onEdit != null)
                        InkWell(
                          onTap: onEdit,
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
                      if (onDelete != null)
                        InkWell(
                          onTap: onDelete,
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
    );
  }
}
