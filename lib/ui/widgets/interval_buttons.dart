import 'package:flutter/material.dart';
import '../../domain/enums/interval_type.dart';
import '../../core/theme/app_colors.dart';

class IntervalButtons extends StatelessWidget {
  final IntervalType? selected;
  final void Function(IntervalType)? onSelect;
  final bool enabled;

  const IntervalButtons({
    super.key,
    this.selected,
    this.onSelect,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: IntervalType.trainable.map((interval) {
        final isSelected = interval == selected;
        return GestureDetector(
          onTap: enabled ? () => onSelect?.call(interval) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(10),
              border: isSelected
                  ? Border.all(color: AppColors.primaryLight, width: 1.5)
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  interval.shortName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  interval.name,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
