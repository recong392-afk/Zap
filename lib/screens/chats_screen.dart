import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';
import 'find_person_sheet.dart';

/// Les discussions : conversations privées et groupes. On ajoute quelqu'un par e-mail, numéro ou code de compte.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _dms = [];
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
      // La sécurité de la base ne renvoie que les groupes dont on est membre.
      final groups = await _db.from('groups').select('id, name, description, owner_id').order('created_at', ascending: false);
      final dms = await _db.rpc('my_conversations');
      final dmList = List<Map<String, dynamic>>.from(dms as List)
        ..sort((a, b) => ((b['last_at'] as String?) ?? '').compareTo((a['last_at'] as String?) ?? ''));
      if (!mounted) return;
      setState(() {
        _groups = List<Map<String, dynamic>>.from(groups);
        _dms = dmList;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger les discussions';
          _loading = false;
        });
      }
    }
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) => _load());
  }

  void _newChat() {
    showFindPersonSheet(
      context,
      title: 'Nouvelle discussion',
      actionLabel: 'Discuter',
      onPick: (person) async {
        if (!mounted) return;
        _open(ChatScreen(partnerId: person['id'] as String, title: (person['name'] as String?) ?? ''));
      },
    );
  }

  Future<void> _newGroup() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau groupe'),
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
      final row = await _db.from('groups').insert({'name': name, 'owner_id': _me}).select('id').single();
      if (!mounted) return;
      _open(ChatScreen(groupId: row['id'] as String, title: name, isOwner: true));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Création du groupe impossible')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final empty = _dms.isEmpty && _groups.isEmpty;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
            child: Row(
              children: [
                const Expanded(child: Text('Discussions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
                IconButton(tooltip: 'Nouveau groupe', onPressed: _newGroup, icon: const Icon(Icons.group_add_outlined)),
                IconButton(tooltip: 'Nouvelle discussion', onPressed: _newChat, icon: const Icon(Icons.person_add_alt_1_outlined)),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!))
                    : empty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Aucune discussion pour le moment.\nTouche le bonhomme + pour ajouter quelqu’un par e-mail, numéro ou code.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: ZapColors.muted),
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView(
                              children: [
                                for (final d in _dms)
                                  ListTile(
                                    leading: const CircleAvatar(backgroundColor: ZapColors.silver),
                                    title: Row(
                                      children: [
                                        Flexible(child: Text((d['name'] as String?) ?? '')),
                                        if (d['is_vip'] == true) ...[const SizedBox(width: 6), const VipBadge()],
                                      ],
                                    ),
                                    subtitle: Text((d['last_body'] as String?) ?? '',
                                        maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: ZapColors.muted)),
                                    onTap: () => _open(ChatScreen(
                                        partnerId: d['partner_id'] as String, title: (d['name'] as String?) ?? '')),
                                  ),
                                for (final g in _groups)
                                  ListTile(
                                    leading: const CircleAvatar(backgroundColor: ZapColors.blue, child: Icon(Icons.groups, size: 18)),
                                    title: Text((g['name'] as String?) ?? ''),
                                    subtitle: Text((g['description'] as String?) ?? 'Groupe',
                                        maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: ZapColors.muted)),
                                    onTap: () => _open(ChatScreen(
                                      groupId: g['id'] as String,
                                      title: (g['name'] as String?) ?? '',
                                      isOwner: g['owner_id'] == _me,
                                    )),
                                  ),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

/// Une conversation, privée (`partnerId`) ou de groupe (`groupId`), en temps réel.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.groupId, this.partnerId, required this.title, this.isOwner = false});
  final String? groupId;
  final String? partnerId;
  final String title;
  final bool isOwner;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _db = Supabase.instance.client;
  final _text = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _stream = _buildStream();
  String? _error;

  String get _me => _db.auth.currentUser!.id;

  Stream<List<Map<String, dynamic>>> _buildStream() {
    final base = _db.from('messages').stream(primaryKey: ['id']);
    final groupId = widget.groupId;
    if (groupId != null) {
      return base.eq('group_id', groupId).order('created_at', ascending: true);
    }
    // Conversation privée : la base ne laisse passer que nos messages, on garde ceux de cette personne.
    return base.order('created_at', ascending: true);
  }

  bool _belongs(Map<String, dynamic> m) {
    final partner = widget.partnerId;
    if (partner == null) return true;
    final sender = m['sender_id'];
    final recipient = m['recipient_id'];
    return recipient != null && ((sender == _me && recipient == partner) || (sender == partner && recipient == _me));
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _error = 'Écris un message d’abord');
      return;
    }
    setState(() => _error = null);
    _text.clear();
    try {
      await _db.from('messages').insert({
        'sender_id': _me,
        'body': body,
        if (widget.groupId != null) 'group_id': widget.groupId else 'recipient_id': widget.partnerId,
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Message non envoyé, réessaie');
    }
  }

  void _addMember() {
    final groupId = widget.groupId;
    if (groupId == null) return;
    showFindPersonSheet(
      context,
      title: 'Ajouter au groupe',
      actionLabel: 'Ajouter',
      onPick: (person) async {
        try {
          await _db.from('group_members').insert({'group_id': groupId, 'user_id': person['id']});
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${person['name']} a été ajouté')));
        } on PostgrestException catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.code == '23505' ? 'Déjà dans le groupe' : 'Ajout impossible')),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.groupId != null && widget.isOwner)
            IconButton(tooltip: 'Ajouter un membre', onPressed: _addMember, icon: const Icon(Icons.person_add_alt_1_outlined)),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snapshot) {
                final messages = (snapshot.data ?? []).where(_belongs).toList();
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[i];
                    final mine = m['sender_id'] == _me;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: mine ? ZapColors.blue : ZapColors.card,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (m['video_id'] != null)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.play_circle_outline, size: 18, color: ZapColors.cyan),
                                    SizedBox(width: 4),
                                    Text('Publication partagée', style: TextStyle(fontSize: 12, color: ZapColors.cyan)),
                                  ],
                                ),
                              ),
                            Text((m['body'] as String?) ?? ''),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Message'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: _send, icon: const Icon(Icons.arrow_upward), tooltip: 'Envoyer'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
