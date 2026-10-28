import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../screens/citizen_pickup_point_screen.dart';

class CitizenAlternativePickupNotice extends StatelessWidget {
  const CitizenAlternativePickupNotice({super.key});
  @override
  Widget build(BuildContext context) {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return const SizedBox.shrink();
    }
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            snapshot.data?.id != uid ||
            FirebaseAuth.instance.currentUser?.uid != uid) {
          return const SizedBox.shrink();
        }
        final p = snapshot.data?.data()?['endereco']?['pontoColeta'];
        if (p is! Map ||
            p['tipo'] != 'compartilhado' ||
            p['origem'] != 'administracao_ponto_compartilhado') {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Entregue seus resíduos em: ${p['nome'] ?? 'ponto de coleta compartilhado'}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('${p['orientacao'] ?? ''}'),
              const Text(
                'A programação e os avisos de proximidade consideram esse ponto de entrega.',
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CitizenPickupPointScreen(),
                  ),
                ),
                icon: const Icon(Icons.place_outlined),
                label: const Text('Ver ponto de entrega'),
              ),
            ],
          ),
        );
      },
    );
  }
}
