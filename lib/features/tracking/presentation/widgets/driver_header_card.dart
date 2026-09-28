import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class _HeaderData {
  final String motorista;
  final String veiculo;
  final String turno;

  const _HeaderData({
    required this.motorista,
    required this.veiculo,
    required this.turno,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _HeaderData &&
          runtimeType == other.runtimeType &&
          motorista == other.motorista &&
          veiculo == other.veiculo &&
          turno == other.turno;

  @override
  int get hashCode => Object.hash(motorista, veiculo, turno);
}

class DriverHeaderCard extends StatelessWidget {
  final VoidCallback onOpenDrawer;

  const DriverHeaderCard({
    super.key,
    required this.onOpenDrawer,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .95),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x26000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 23,
                backgroundColor: AppColors.primary,
                child: Icon(
                  Icons.local_shipping,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: BlocSelector<TrackingCubit, TrackingState, _HeaderData>(
                  selector: (state) => _HeaderData(
                    motorista: state.motorista,
                    veiculo: state.veiculo,
                    turno: state.turno,
                  ),
                  builder: (context, data) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Rota Limpa',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          data.motorista,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        Text(
                          'Veículo: ${data.veiculo}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        Text(
                          'Turno: ${data.turno}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              IconButton(
                onPressed: onOpenDrawer,
                icon: const Icon(
                  Icons.menu,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
