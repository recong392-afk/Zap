import 'package:flutter/material.dart';

import '../theme.dart';

/// Appels : la mise en page est prête (boutons, récents). Les appels audio et vidéo eux-mêmes demandent
/// un service externe (LiveKit ou Agora) qui n'est pas encore branché.
class CallsScreen extends StatelessWidget {
  const CallsScreen({super.key});

  void _soon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Les appels arrivent bientôt : le service d’appels reste à brancher.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label) => Expanded(
          child: InkWell(
            onTap: () => _soon(context),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(color: ZapColors.card, shape: BoxShape.circle),
                    child: Icon(icon, color: ZapColors.ice),
                  ),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontSize: 12, color: ZapColors.silver)),
                ],
              ),
            ),
          ),
        );
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _soon(context),
        backgroundColor: ZapColors.cyan,
        foregroundColor: ZapColors.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        tooltip: 'Nouvel appel',
        child: const Icon(Icons.add_call),
      ),
      body: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Expanded(child: Text('Appels', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
                  IconButton(tooltip: 'Rechercher', onPressed: () => _soon(context), icon: const Icon(Icons.search)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  action(Icons.call, 'Appeler'),
                  action(Icons.event, 'Planifier'),
                  action(Icons.dialpad, 'Clavier'),
                  action(Icons.favorite_border, 'Favoris'),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text('Récents', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Aucun appel pour le moment.\nL’historique de tes appels audio et vidéo apparaîtra ici.',
                style: TextStyle(color: ZapColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
