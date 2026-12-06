import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';

/// Ouvre les commentaires d'une vidéo dans un panneau en bas de l'écran.
Future<void> showCommentsSheet(BuildContext context, String videoId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ZapColors.card,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.7,
        child: _CommentsSheet(videoId: videoId),
      ),
    ),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.videoId});
  final String videoId;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _db = Supabase.instance.client;
  final _text = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _db
          .from('comments')
          .select('id, body, profiles!author_id(name, handle, is_vip)')
          .eq('video_id', widget.videoId)
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        _items = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger les commentaires';
          _loading = false;
        });
      }
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _error = 'Écris un commentaire d’abord');
      return;
    }
    setState(() => _error = null);
    _text.clear();
    try {
      await _db.from('comments').insert({
        'video_id': widget.videoId,
        'author_id': _db.auth.currentUser!.id,
        'body': body,
      });
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = 'Commentaire non envoyé, réessaie');
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Commentaires', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? const Center(child: Text('Aucun commentaire pour le moment'))
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, i) {
                        final c = _items[i];
                        final p = c['profiles'] as Map<String, dynamic>?;
                        return ListTile(
                          leading: const CircleAvatar(radius: 16, backgroundColor: ZapColors.blue),
                          title: Row(
                            children: [
                              Text('@${(p?['handle'] as String?) ?? ''}',
                                  style: const TextStyle(fontSize: 12, color: ZapColors.silver)),
                              if (p?['is_vip'] == true) ...[const SizedBox(width: 6), const VipBadge()],
                            ],
                          ),
                          subtitle: Text((c['body'] as String?) ?? '',
                              style: const TextStyle(color: ZapColors.ice)),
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
                    decoration: const InputDecoration(hintText: 'Ajouter un commentaire'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _send,
                  icon: const Icon(Icons.arrow_upward),
                  tooltip: 'Envoyer',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
