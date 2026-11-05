import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class CitizenActionStyles {
  static ButtonStyle forContext(BuildContext context) =>
      OutlinedButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        side: BorderSide(color: Theme.of(context).colorScheme.outline),
      );
  static ButtonStyle get secondary => OutlinedButton.styleFrom(
    foregroundColor: AppColors.navy,
    side: const BorderSide(color: AppColors.blueDark),
  );
}

/// Elementos visuais do morador, sem alterar o tema dos outros produtos.
class CitizenSectionHeading extends StatelessWidget {
  const CitizenSectionHeading({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: AppColors.mint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: AppColors.operationalGreenDark, size: 24),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class CitizenActionTile extends StatelessWidget {
  const CitizenActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: AppColors.borderLight),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon, color: AppColors.blueDark, size: 27),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 19,
              color: AppColors.blueDark,
            ),
          ],
        ),
      ),
    ),
  );
}

class CitizenCollectionStatus extends StatelessWidget {
  const CitizenCollectionStatus({
    super.key,
    required this.title,
    required this.message,
    this.active = false,
    this.urgent = false,
    this.passed = false,
  });
  final String title, message;
  final bool active, urgent, passed;
  @override
  Widget build(BuildContext context) {
    final color = urgent
        ? const Color(0xFF915000)
        : active || passed
        ? AppColors.operationalGreenDark
        : AppColors.blueDark;
    final icon = urgent
        ? Icons.notifications_active_rounded
        : passed
        ? Icons.task_alt_rounded
        : active
        ? Icons.local_shipping_rounded
        : Icons.info_outline_rounded;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: urgent
            ? const Color(0xFFFFF4DF)
            : active || passed
            ? AppColors.mint
            : const Color(0xFFEDF5FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}
