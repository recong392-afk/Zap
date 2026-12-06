import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';
import 'profile_screen.dart';

/// La recherche de personnes par pseudo ou par nom.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _db = Supabase.instance.client;
  final _text = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _busy = false;
  bool _searched = false;
  String? _error;

  Future<void> _search() async {
    final q = _text.text.trim().replaceAll(RegExp(r'[,()%*]'), '');
    if (q.length < 2) {
      setState(() => _error = 'Tape au moins 2 lettres');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await _db
          .from('profiles')
          .select('id, name, handle, is_vip')
          .or('handle.ilike.%$q%,name.ilike.%$q%')
          .limit(20);
      if (mounted) {
        setState(() {
          _results = List<Map<String, dynamic>>.from(rows);
          _searched = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Recherche impossible, réessaie');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
        title: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(hintText: 'Rechercher une personne'),
        ),
        actions: [IconButton(tooltip: 'Rechercher', onPressed: _search, icon: const Icon(Icons.search))],
      ),
      body: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
            ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: _searched && _results.isEmpty
                ? const Center(child: Text('Aucun résultat'))
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, i) {
                      final p = _results[i];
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
                  ),
          ),
        ],
      ),
    );
  }
}
