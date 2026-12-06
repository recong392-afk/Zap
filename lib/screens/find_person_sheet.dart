import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';

/// Une feuille pour retrouver une personne par e-mail, numéro de téléphone ou code de compte.
/// `onPick` est appelé avec la personne trouvée, après la fermeture de la feuille.
Future<void> showFindPersonSheet(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required Future<void> Function(Map<String, dynamic> person) onPick,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ZapColors.card,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _FindPerson(
        title: title,
        actionLabel: actionLabel,
        onPick: (person) {
          Navigator.of(ctx).pop();
          onPick(person);
        },
      ),
    ),
  );
}

class _FindPerson extends StatefulWidget {
  const _FindPerson({required this.title, required this.actionLabel, required this.onPick});
  final String title;
  final String actionLabel;
  final void Function(Map<String, dynamic> person) onPick;

  @override
  State<_FindPerson> createState() => _FindPersonState();
}

class _FindPersonState extends State<_FindPerson> {
  final _db = Supabase.instance.client;
  final _query = TextEditingController();
  String? _myCode;
  Map<String, dynamic>? _found;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMyCode();
  }

  Future<void> _loadMyCode() async {
    try {
      final row = await _db.from('profiles').select('account_code').eq('id', _db.auth.currentUser!.id).single();
      if (mounted) setState(() => _myCode = row['account_code'] as String?);
    } catch (_) {
      // Le code reste simplement masqué si on ne peut pas le lire.
    }
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 3) {
      setState(() => _error = 'Entre un e-mail, un numéro ou un code');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _found = null;
    });
    try {
      final rows = await _db.rpc('find_profile', params: {'q': q});
      final list = List<Map<String, dynamic>>.from(rows as List);
      if (!mounted) return;
      setState(() {
        if (list.isEmpty) {
          _error = 'Aucun compte trouvé avec cette information';
        } else {
          _found = list.first;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Recherche impossible, réessaie');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 12),
          TextField(
            controller: _query,
            onSubmitted: (_) => _search(),
            decoration: const InputDecoration(hintText: 'E-mail, numéro (+243…) ou code du compte'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _search,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Rechercher'),
          ),
          if (found != null) ...[
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(backgroundColor: ZapColors.blue),
              title: Row(
                children: [
                  Flexible(child: Text((found['name'] as String?) ?? '')),
                  if (found['is_vip'] == true) ...[const SizedBox(width: 6), const VipBadge()],
                ],
              ),
              subtitle: Text('@${(found['handle'] as String?) ?? ''}',
                  style: const TextStyle(color: ZapColors.muted)),
              trailing: FilledButton(onPressed: () => widget.onPick(found), child: Text(widget.actionLabel)),
            ),
          ],
          if (_myCode != null) ...[
            const Divider(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text('Ton code : $_myCode', style: const TextStyle(color: ZapColors.silver)),
                ),
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _myCode!));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié')));
                  },
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text('Copier'),
                ),
              ],
            ),
            const Text('Partage ton code pour qu’on t’ajoute.',
                style: TextStyle(color: ZapColors.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
