import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class ReplayButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool enabled;

  const ReplayButton({
    super.key,
    this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      icon: const Icon(Icons.replay_rounded),
      iconSize: 32,
      color: enabled ? AppColors.textPrimary : AppColors.textSecondary,
      tooltip: '重播',
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
