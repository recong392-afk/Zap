import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'find_person_sheet.dart';
import 'profile_screen.dart';

/// Le total de messages non lus, affiché sur l'onglet Discussions.
final ValueNotifier<int> unreadTotal = ValueNotifier<int>(0);

/// Discussions, comme dans une messagerie classique : titre, appareil photo, recherche, liste, bouton d'écriture.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _db = Supabase.instance.client;
  final _search = TextEditingController();
  List<Map<String, dynamic>> _chats = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;

  String get _me => _db.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  Future<void> _load() async {
    try {
      final rows = await _db.rpc('my_chats');
      final list = List<Map<String, dynamic>>.from(rows as List)
        ..sort((a, b) => ((b['last_at'] as String?) ?? '').compareTo((a['last_at'] as String?) ?? ''));
      if (!mounted) return;
      unreadTotal.value = list.fold<int>(0, (sum, c) => sum + ((c['unread'] as num?)?.toInt() ?? 0));
      setState(() {
        _chats = list;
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

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) => _load());
  }

  void _openChat(Map<String, dynamic> c) {
    final isGroup = c['kind'] == 'group';
    _open(ChatScreen(
      groupId: isGroup ? c['chat_id'] as String : null,
      partnerId: isGroup ? null : c['chat_id'] as String,
      title: (c['name'] as String?) ?? '',
    ));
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

  void _compose() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ZapColors.card,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined, color: ZapColors.cyan),
              title: const Text('Nouvelle discussion'),
              subtitle: const Text('Par e-mail, numéro ou code du compte'),
              onTap: () {
                Navigator.of(ctx).pop();
                _newChat();
              },
            ),
            ListTile(
              leading: const Icon(Icons.group_add_outlined, color: ZapColors.cyan),
              title: const Text('Nouveau groupe'),
              onTap: () {
                Navigator.of(ctx).pop();
                _newGroup();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final shown = q.isEmpty ? _chats : _chats.where((c) => ((c['name'] as String?) ?? '').toLowerCase().contains(q)).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _compose,
        backgroundColor: ZapColors.cyan,
        foregroundColor: ZapColors.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        tooltip: 'Nouvelle discussion',
        child: const Icon(Icons.add_comment),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
              child: Row(
                children: [
                  const Expanded(child: Text('Zap', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
                  IconButton(tooltip: 'Caméra', onPressed: () => openCamera(context), icon: const Icon(Icons.photo_camera_outlined)),
                  PopupMenuButton<String>(
                    tooltip: 'Menu',
                    onSelected: (v) {
                      if (v == 'profile') _open(const ProfileScreen(userId: null, standalone: true));
                      if (v == 'group') _newGroup();
                      if (v == 'logout') _db.auth.signOut();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'profile', child: Text('Mon profil')),
                      PopupMenuItem(value: 'group', child: Text('Nouveau groupe')),
                      PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Rechercher dans Zap',
                  prefixIcon: Icon(Icons.search),
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : shown.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Aucune discussion pour le moment.\nTouche le bouton en bas pour écrire à quelqu’un, par e-mail, numéro ou code.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: ZapColors.muted),
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.builder(
                                itemCount: shown.length,
                                itemBuilder: (context, i) => _ChatTile(chat: shown[i], me: _me, onTap: () => _openChat(shown[i])),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({required this.chat, required this.me, required this.onTap});
  final Map<String, dynamic> chat;
  final String me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = (chat['name'] as String?) ?? '';
    final unread = (chat['unread'] as num?)?.toInt() ?? 0;
    final body = (chat['last_body'] as String?) ?? '';
    final mine = chat['last_sender'] == me;
    final isGroup = chat['kind'] == 'group';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            ZapAvatar(name: name, size: 54, icon: isGroup ? Icons.groups : null),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
                      ),
                      if (chat['is_vip'] == true) ...[const SizedBox(width: 6), const VipBadge()],
                      const Spacer(),
                      Text(timeLabel(chat['last_at'] as String?),
                          style: TextStyle(fontSize: 12, color: unread > 0 ? ZapColors.cyan : ZapColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (mine) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.done, size: 16, color: ZapColors.muted)),
                      Expanded(
                        child: Text(body.isEmpty ? (isGroup ? 'Groupe' : 'Nouvelle discussion') : body,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ZapColors.muted)),
                      ),
                      if (unread > 0)
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: ZapColors.cyan, borderRadius: BorderRadius.circular(12)),
                          child: Text('$unread',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ZapColors.night)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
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
  String get _key => widget.groupId != null ? 'group:${widget.groupId}' : 'dm:${widget.partnerId}';

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  Future<void> _markRead() async {
    try {
      await _db.from('chat_reads').upsert({
        'user_id': _me,
        'chat_key': _key,
        'last_read_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Le compteur de messages non lus se mettra à jour plus tard.
    }
  }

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
      _markRead();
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
    _markRead();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ZapAvatar(name: widget.title, size: 38, icon: widget.groupId != null ? Icons.groups : null),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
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
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
                        decoration: BoxDecoration(
                          color: mine ? ZapColors.blue : ZapColors.card,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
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
                            Align(alignment: Alignment.centerLeft, child: Text((m['body'] as String?) ?? '')),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(timeLabel(m['created_at'] as String?), style: const TextStyle(fontSize: 11, color: ZapColors.muted)),
                                if (mine) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.done, size: 14, color: ZapColors.muted)),
                              ],
                            ),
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
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Message', contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    style: IconButton.styleFrom(backgroundColor: ZapColors.cyan, foregroundColor: ZapColors.night),
                    icon: const Icon(Icons.send),
                    tooltip: 'Envoyer',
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
