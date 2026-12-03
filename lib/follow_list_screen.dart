import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';
import 'profile_screen.dart';

/// La liste des abonnés ou des abonnements d'une personne.
class FollowListScreen extends StatefulWidget {
  const FollowListScreen({super.key, required this.userId, required this.followers});
  final String userId;
  final bool followers;

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  final _db = Supabase.instance.client;
  late final Future<List<Map<String, dynamic>>> _people = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final column = widget.followers ? 'follower_id' : 'followed_id';
    final filter = widget.followers ? 'followed_id' : 'follower_id';
    final rows = await _db
        .from('follows')
        .select('profiles!$column(id, name, handle, is_vip)')
        .eq(filter, widget.userId);
    return [
      for (final r in rows)
        if (r['profiles'] != null) Map<String, dynamic>.from(r['profiles'] as Map),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.followers ? 'Abonnés' : 'Abonnements')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _people,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Impossible de charger la liste'));
          }
          final people = snapshot.data ?? [];
          if (people.isEmpty) {
            return const Center(child: Text('Personne pour le moment'));
          }
          return ListView.builder(
            itemCount: people.length,
            itemBuilder: (context, i) {
              final p = people[i];
              return ListTile(
                leading: const CircleAvatar(backgroundColor: ZapColors.blue),
                title: Row(
                  children: [
                    Flexible(child: Text((p['name'] as String?) ?? '')),
                    if (p['is_vip'] == true) ...[const SizedBox(width: 6), const VipBadge()],
                  ],
                ),
                subtitle: Text('@${(p['handle'] as String?) ?? ''}',
                    style: const TextStyle(color: ZapColors.muted)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ProfileScreen(userId: p['id'] as String)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
