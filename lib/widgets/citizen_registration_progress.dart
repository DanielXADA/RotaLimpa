import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class CitizenRegistrationProgress extends StatelessWidget {
  const CitizenRegistrationProgress({super.key, required this.step});
  final int step;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          Text(
            'Etapa ${step + 1} de 4',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text('${((step + 1) * 25)}% do formulário'),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          for (var i = 0; i < 4; i++)
            Expanded(
              child: Container(
                height: 5,
                margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: i <= step
                      ? AppColors.operationalGreenDark
                      : AppColors.borderLight,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < 4; i++)
            Chip(
              avatar: Icon(
                i < step
                    ? Icons.check
                    : const [
                        Icons.person_outline,
                        Icons.mail_outline,
                        Icons.place_outlined,
                        Icons.lock_outline,
                      ][i],
                size: 16,
                color: i == step ? AppColors.navy : AppColors.textMuted,
              ),
              backgroundColor: i == step
                  ? AppColors.mint
                  : AppColors.background,
              label: Text(
                const ['Dados', 'Contato', 'Endereço', 'Acesso'][i],
                style: const TextStyle(fontSize: 11, color: AppColors.navy),
              ),
              side: BorderSide.none,
            ),
        ],
      ),
    ],
  );
}
