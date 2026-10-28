import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';
import 'navigation_instruction.dart';

/// Routine status stays in details; only navigation and warnings cover the map.
class RouteStatusBanner extends StatelessWidget {
  const RouteStatusBanner({super.key, required this.onOpenDrawer});
  final VoidCallback onOpenDrawer;
  @override
  Widget build(BuildContext context) => Positioned(
    top: 0,
    left: 12,
    right: 12,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Material(
                    elevation: 3,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: const NavigationInstruction(),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: IconButton(
                    tooltip: 'Abrir menu',
                    onPressed: onOpenDrawer,
                    icon: const Icon(Icons.menu),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ),
              ],
            ),
            BlocBuilder<TrackingCubit, TrackingState>(
              buildWhen: (a, b) =>
                  a.desvioDetectado != b.desvioDetectado ||
                  a.calculandoRotaReal != b.calculandoRotaReal,
              builder: (context, state) {
                if (!state.desvioDetectado && !state.calculandoRotaReal) {
                  return const SizedBox.shrink();
                }
                return Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: state.desvioDetectado
                        ? const Color(0xffffe6ba)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        state.desvioDetectado
                            ? Icons.warning_amber_rounded
                            : Icons.sync,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.desvioDetectado
                              ? 'Fora do percurso • confira o trajeto'
                              : 'Calculando percurso…',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
