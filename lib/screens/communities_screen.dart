import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';
import 'chats_screen.dart';

/// Communautés : un regroupement de groupes, avec un groupe « Annonces ».
class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _communities = [];
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;
  String? _error;

  String get _me => _db.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final communities = await _db.from('communities').select('id, name, owner_id').order('created_at', ascending: false);
      final groups = await _db
          .from('groups')
          .select('id, name, description, owner_id, community_id')
          .not('community_id', 'is', null)
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        _communities = List<Map<String, dynamic>>.from(communities);
        _groups = List<Map<String, dynamic>>.from(groups);
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger les communautés';
          _loading = false;
        });
      }
    }
  }

  Future<void> _create() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle communauté'),
        content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(hintText: 'Nom de la communauté')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(controller.text.trim()), child: const Text('Créer')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      final row = await _db.from('communities').insert({'name': name, 'owner_id': _me}).select('id').single();
      await _db.from('groups').insert({
        'name': 'Annonces',
        'description': 'Annonces de $name',
        'owner_id': _me,
        'community_id': row['id'],
      });
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Création impossible, réessaie')));
    }
  }

  Future<void> _addGroup(Map<String, dynamic> community) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau groupe dans la communauté'),
        content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(hintText: 'Nom du groupe')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(controller.text.trim()), child: const Text('Créer')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await _db.from('groups').insert({'name': name, 'owner_id': _me, 'community_id': community['id']});
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Création impossible, réessaie')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Text('Communautés', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                      ),
                      ListTile(
                        leading: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(color: ZapColors.card, borderRadius: BorderRadius.circular(16)),
                              child: const Icon(Icons.groups, color: ZapColors.silver, size: 30),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(color: ZapColors.cyan, shape: BoxShape.circle),
                                child: const Icon(Icons.add, size: 16, color: ZapColors.night),
                              ),
                            ),
                          ],
                        ),
                        title: const Text('Nouvelle communauté', style: TextStyle(fontWeight: FontWeight.w700)),
                        onTap: _create,
                      ),
                      for (final c in _communities) ...[
                        const Divider(height: 24),
                        ListTile(
                          leading: ZapAvatar(name: (c['name'] as String?) ?? '', size: 56, icon: Icons.groups),
                          title: Text((c['name'] as String?) ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                          trailing: c['owner_id'] == _me
                              ? IconButton(tooltip: 'Ajouter un groupe', onPressed: () => _addGroup(c), icon: const Icon(Icons.add_circle_outline))
                              : null,
                        ),
                        for (final g in _groups.where((g) => g['community_id'] == c['id']))
                          ListTile(
                            contentPadding: const EdgeInsets.only(left: 28, right: 16),
                            leading: g['name'] == 'Annonces'
                                ? Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(color: ZapColors.blue, borderRadius: BorderRadius.circular(14)),
                                    child: const Icon(Icons.campaign, color: ZapColors.ice),
                                  )
                                : ZapAvatar(name: (g['name'] as String?) ?? '', size: 48, icon: Icons.groups),
                            title: Text((g['name'] as String?) ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text((g['description'] as String?) ?? 'Groupe', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: ZapColors.muted)),
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(
                                  builder: (_) => ChatScreen(groupId: g['id'] as String, title: (g['name'] as String?) ?? '', isOwner: g['owner_id'] == _me),
                                ))
                                .then((_) => _load()),
                          ),
                      ],
                      if (_communities.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Une communauté réunit plusieurs groupes avec un groupe « Annonces ».\nTouche « Nouvelle communauté » pour commencer.',
                            style: TextStyle(color: ZapColors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
