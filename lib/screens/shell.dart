import 'package:flutter/material.dart';

import '../theme.dart';
import 'camera_screen.dart';
import 'chats_screen.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';

const _shadow = [Shadow(blurRadius: 6, color: Colors.black54)];

/// La barre du bas : accueil, discussions, caméra, appels, profil.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const FeedScreen(),
      const ChatsScreen(),
      _index == 2 ? const CameraScreen() : const SizedBox.shrink(),
      const _Soon(title: 'Appels', hint: 'À construire : LiveKit ou Agora pour les appels audio et vidéo.'),
      const ProfileScreen(),
    ];
    final onFeed = _index == 0;
    return Scaffold(
      extendBody: onFeed,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        backgroundColor: onFeed ? Colors.transparent : null,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined, shadows: _shadow), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline, shadows: _shadow), label: 'Discussions'),
          NavigationDestination(icon: Icon(Icons.add_circle_outline, shadows: _shadow), label: 'Caméra'),
          NavigationDestination(icon: Icon(Icons.call_outlined, shadows: _shadow), label: 'Appels'),
          NavigationDestination(icon: Icon(Icons.person_outline, shadows: _shadow), label: 'Profil'),
        ],
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, color: ZapColors.ice)),
            const SizedBox(height: 8),
            Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.muted)),
          ],
        ),
      ),
    );
  }
}
