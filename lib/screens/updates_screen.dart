import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../edit_engine.dart';
import '../effects.dart';
import '../sounds.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'search_screen.dart';

/// Actus : les statuts de 24 heures. « Mon statut », puis les mises à jour récentes des personnes que tu suis ou avec qui tu discutes.
class UpdatesScreen extends StatefulWidget {
  const UpdatesScreen({super.key});

  @override
  State<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends State<UpdatesScreen> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _mine = [];
  List<_Author> _authors = [];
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
      final since = DateTime.now().toUtc().subtract(const Duration(hours: 24)).toIso8601String();
      final rows = await _db
          .from('statuses')
          .select('id, author_id, media_url, media_type, caption, effect, edit_data, created_at, profiles!author_id(name, handle, is_vip)')
          .gte('created_at', since)
          .order('created_at', ascending: true);
      final seenRows = await _db.from('status_views').select('status_id').eq('viewer_id', _me);
      final seen = {for (final r in seenRows) r['status_id'] as String};
      final all = List<Map<String, dynamic>>.from(rows);
      final byAuthor = <String, _Author>{};
      for (final s in all) {
        final id = s['author_id'] as String;
        if (id == _me) continue;
        final profile = (s['profiles'] as Map?) ?? {};
        byAuthor.putIfAbsent(id, () => _Author(id, (profile['name'] as String?) ?? '', profile['is_vip'] == true)).items.add(s);
      }
      final authors = byAuthor.values.toList();
      for (final a in authors) {
        a.unseen = a.items.any((s) => !seen.contains(s['id']));
      }
      authors.sort((a, b) {
        if (a.unseen != b.unseen) return a.unseen ? -1 : 1;
        return ((b.items.last['created_at'] as String)).compareTo(a.items.last['created_at'] as String);
      });
      if (!mounted) return;
      setState(() {
        _mine = all.where((s) => s['author_id'] == _me).toList();
        _authors = authors;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger les actus';
          _loading = false;
        });
      }
    }
  }

  Future<void> _view(List<Map<String, dynamic>> items) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StatusViewer(items: items)));
    _load();
  }

  Future<void> _add() async {
    await openCamera(context, status: true);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        backgroundColor: ZapColors.cyan,
        foregroundColor: ZapColors.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        tooltip: 'Ajouter un statut',
        child: const Icon(Icons.add_a_photo),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                          child: Row(
                            children: [
                              const Expanded(child: Text('Actus', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
                              IconButton(
                                tooltip: 'Rechercher',
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                                icon: const Icon(Icons.search),
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text('Statut', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        ),
                        ListTile(
                          leading: ZapAvatar(name: 'Moi', size: 56, ring: _mine.isEmpty ? null : ZapColors.cyan, icon: Icons.person),
                          title: const Text('Mon statut', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            _mine.isEmpty ? 'Appuie pour ajouter un statut' : agoLabel(_mine.last['created_at'] as String?),
                            style: const TextStyle(color: ZapColors.muted),
                          ),
                          onTap: _mine.isEmpty ? _add : () => _view(_mine),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text('Mises à jour récentes', style: TextStyle(color: ZapColors.muted, fontWeight: FontWeight.w600)),
                        ),
                        if (_authors.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Aucun statut pour le moment.\nTu vois ceux des personnes que tu suis ou avec qui tu discutes.',
                              style: TextStyle(color: ZapColors.muted),
                            ),
                          ),
                        for (final a in _authors)
                          ListTile(
                            leading: ZapAvatar(name: a.name, size: 56, ring: a.unseen ? ZapColors.cyan : ZapColors.line),
                            title: Row(
                              children: [
                                Flexible(child: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                                if (a.vip) ...[const SizedBox(width: 6), const VipBadge()],
                              ],
                            ),
                            subtitle: Text(agoLabel(a.items.last['created_at'] as String?), style: const TextStyle(color: ZapColors.muted)),
                            onTap: () => _view(a.items),
                          ),
                        const SizedBox(height: 90),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _Author {
  _Author(this.id, this.name, this.vip);
  final String id;
  final String name;
  final bool vip;
  final List<Map<String, dynamic>> items = [];
  bool unseen = false;
}

/// Le lecteur de statuts : toucher à droite pour passer au suivant, à gauche pour revenir.
/// Les statuts montés dans Zap Studio gardent leurs morceaux, leurs textes et leur musique.
class StatusViewer extends StatefulWidget {
  const StatusViewer({super.key, required this.items});
  final List<Map<String, dynamic>> items;

  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> {
  final _db = Supabase.instance.client;
  int _index = 0;
  VideoPlayerController? _player;
  EditPlayer? _ep;
  MusicPlayer? _music;
  EditData _edit = EditData();
  Timer? _timer;

  Map<String, dynamic> get _current => widget.items[_index];

  @override
  void initState() {
    super.initState();
    _show();
  }

  Future<void> _cleanup() async {
    _timer?.cancel();
    _ep?.dispose();
    _ep = null;
    await _music?.dispose();
    _music = null;
    final old = _player;
    if (mounted) setState(() => _player = null);
    await old?.dispose();
  }

  Future<void> _show() async {
    await _cleanup();
    final item = _current;
    try {
      await _db.from('status_views').upsert({'status_id': item['id'], 'viewer_id': _db.auth.currentUser!.id});
    } catch (_) {
      // Le statut reste affiché même si la vue n'est pas enregistrée.
    }
    final data = EditData.fromJson(item['edit_data']) ?? EditData();
    _edit = data;
    final sound = soundByKey(data.musicKey);
    if (sound != null) {
      final m = MusicPlayer();
      _music = m;
      await m.load(sound, data.musicVol);
      await m.play();
    }
    final url = item['media_url'] as String?;
    if (item['media_type'] == 'video' && url != null) {
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      try {
        await player.initialize();
      } catch (_) {
        await player.dispose();
        _timer = Timer(const Duration(seconds: 3), _next);
        return;
      }
      if (!mounted) {
        await player.dispose();
        return;
      }
      final ep = EditPlayer(player, data);
      _ep = ep;
      setState(() => _player = player);
      await ep.start();
      final total = data.segments.isEmpty ? player.value.duration.inMilliseconds : data.totalMs;
      _timer = Timer(Duration(milliseconds: total + 300), _next);
    } else {
      _timer = Timer(const Duration(seconds: 6), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    if (_index >= widget.items.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _index++);
    _show();
  }

  void _previous() {
    if (_index == 0) return;
    setState(() => _index--);
    _show();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ep?.dispose();
    _player?.dispose();
    _music?.dispose();
    super.dispose();
  }

  Widget _texts(List<String> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final t in items) Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _current;
    final url = item['media_url'] as String?;
    final player = _player;
    final caption = (item['caption'] as String?) ?? '';
    final isVideo = item['media_type'] == 'video';
    Widget media = const Center(child: CircularProgressIndicator());
    if (!isVideo && url != null) {
      media = EffectLayer(
        effectId: item['effect'] as String?,
        child: Image.network(url, fit: BoxFit.contain, width: double.infinity, height: double.infinity),
      );
    } else if (player != null && player.value.isInitialized) {
      media = EffectLayer(effectId: item['effect'] as String?, child: Center(child: AspectRatio(aspectRatio: player.value.aspectRatio, child: VideoPlayer(player))));
    }
    final ep = _ep;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => d.localPosition.dx > MediaQuery.sizeOf(context).width / 2 ? _next() : _previous(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            media,
            IgnorePointer(
              child: Center(
                child: ep == null
                    ? _texts([for (final t in _edit.texts) t.text])
                    : ValueListenableBuilder<int>(
                        valueListenable: ep.outputMs,
                        builder: (context, ms, _) => _texts([for (final t in _edit.texts) if (ms >= t.startMs && ms < t.endMs) t.text]),
                      ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.items.length; i++)
                          Expanded(
                            child: Container(
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i <= _index ? ZapColors.ice : ZapColors.ice.withAlpha(70),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Fermer',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: ZapColors.ice, shadows: zapTextShadow),
                    ),
                  ),
                  const Spacer(),
                  if (caption.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(caption, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: ZapColors.ice, shadows: zapTextShadow)),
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
