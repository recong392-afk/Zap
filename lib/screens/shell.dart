import 'package:flutter/material.dart';

import '../theme.dart';
import 'calls_screen.dart';
import 'chats_screen.dart';
import 'communities_screen.dart';
import 'feed_screen.dart';
import 'updates_screen.dart';

/// La barre du bas : Accueil (fil), Discussions, Actus (statuts), Communautés, Appels.
/// La caméra s'ouvre avec le « + » du fil, l'icône appareil photo des Discussions ou le bouton des Actus.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    const pages = <Widget>[
      FeedScreen(),
      ChatsScreen(),
      UpdatesScreen(),
      CommunitiesScreen(),
      CallsScreen(),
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
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined, shadows: zapTextShadow), selectedIcon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(
            icon: ValueListenableBuilder<int>(
              valueListenable: unreadTotal,
              builder: (context, n, _) => Badge(
                isLabelVisible: n > 0,
                label: Text(n > 99 ? '99+' : '$n'),
                backgroundColor: ZapColors.cyan,
                textColor: ZapColors.night,
                child: const Icon(Icons.chat_bubble_outline, shadows: zapTextShadow),
              ),
            ),
            selectedIcon: const Icon(Icons.chat_bubble),
            label: 'Discussions',
          ),
          const NavigationDestination(icon: Icon(Icons.donut_large_outlined, shadows: zapTextShadow), selectedIcon: Icon(Icons.donut_large), label: 'Actus'),
          const NavigationDestination(icon: Icon(Icons.groups_outlined, shadows: zapTextShadow), selectedIcon: Icon(Icons.groups), label: 'Communautés'),
          const NavigationDestination(icon: Icon(Icons.call_outlined, shadows: zapTextShadow), selectedIcon: Icon(Icons.call), label: 'Appels'),
        ],
      ),
    );
  }
}
