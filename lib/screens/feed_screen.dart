import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../edit_engine.dart';
import '../effects.dart';
import '../sounds.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'comments_sheet.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

const _cols =
    'id, author_id, caption, sound, video_url, media_type, effect, edit_data, trim_start_ms, trim_end_ms, speed, overlay_text, profiles!author_id(name, handle, is_vip)';

enum _FeedTab { follow, friends, discover }

class _FeedData {
  _FeedData(this.videos, this.followed, this.stats);
  final List<Map<String, dynamic>> videos;
  final Set<String> followed;
  final Map<String, Map<String, dynamic>> stats;
}

/// Le fil plein écran : barre transparente en haut (LIVE, Suivis, Ami(e)s, Pour toi, recherche, créer),
/// barre du bas transparente (voir shell.dart), boutons à droite avec le compte à suivre (+).
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _db = Supabase.instance.client;
  _FeedTab _tab = _FeedTab.discover;
  int _current = 0;
  late Future<_FeedData> _future = _load();

  Future<_FeedData> _load() async {
    final me = _db.auth.currentUser!.id;
    final followedRows = await _db.from('follows').select('followed_id').eq('follower_id', me);
    final followed = {for (final r in followedRows) r['followed_id'] as String};
    var query = _db.from('videos').select(_cols);
    if (_tab == _FeedTab.follow) {
      if (followed.isEmpty) return _FeedData([], followed, {});
      query = query.inFilter('author_id', followed.toList());
    } else if (_tab == _FeedTab.friends) {
      final followerRows = await _db.from('follows').select('follower_id').eq('followed_id', me);
      final friends = followed.intersection({for (final r in followerRows) r['follower_id'] as String});
      if (friends.isEmpty) return _FeedData([], followed, {});
      query = query.inFilter('author_id', friends.toList());
    }
    final rows = await query.order('created_at', ascending: false).limit(30);
    final videos = List<Map<String, dynamic>>.from(rows);
    return _FeedData(videos, followed, await _stats([for (final v in videos) v['id'] as String]));
  }

  /// Les compteurs (j'aime, commentaires, favoris, partages). Sans eux, les boutons s'affichent sans chiffre.
  Future<Map<String, Map<String, dynamic>>> _stats(List<String> ids) async {
    if (ids.isEmpty) return {};
    try {
      final rows = await _db.rpc('video_stats', params: {'video_ids': ids});
      return {for (final r in List<Map<String, dynamic>>.from(rows as List)) r['video_id'] as String: r};
    } catch (_) {
      return {};
    }
  }

  void _select(_FeedTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _current = 0;
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: ZapColors.night),
        _content(),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Les lives arrivent bientôt'))),
                  child: Container(
                    margin: const EdgeInsets.only(left: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(border: Border.all(color: ZapColors.ice, width: 1.5), borderRadius: BorderRadius.circular(6)),
                    child: const Text('LIVE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow)),
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _tabLabel('Suivis', _FeedTab.follow),
                      const SizedBox(width: 14),
                      _tabLabel('Ami(e)s', _FeedTab.friends),
                      const SizedBox(width: 14),
                      _tabLabel('Pour toi', _FeedTab.discover),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Rechercher',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                  icon: const Icon(Icons.search, color: ZapColors.ice, shadows: zapTextShadow),
                ),
                IconButton(
                  tooltip: 'Créer',
                  onPressed: () => openCamera(context),
                  icon: const Icon(Icons.add_box_outlined, color: ZapColors.ice, shadows: zapTextShadow),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _tabLabel(String label, _FeedTab tab) {
    final selected = _tab == tab;
    return GestureDetector(
      onTap: () => _select(tab),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: selected ? ZapColors.ice : Colors.transparent, width: 2.5))),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? ZapColors.ice : ZapColors.ice.withAlpha(160),
            shadows: zapTextShadow,
          ),
        ),
      ),
    );
  }

  Widget _content() {
    return FutureBuilder<_FeedData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || snapshot.data == null) {
          return const _Message('Impossible de charger le fil', 'Vérifie ta connexion et réessaie.');
        }
        final data = snapshot.data!;
        if (data.videos.isEmpty) {
          switch (_tab) {
            case _FeedTab.follow:
              return const _Message('Tu ne suis personne pour le moment', 'Suis des comptes depuis « Pour toi » avec le bouton +.');
            case _FeedTab.friends:
              return const _Message('Pas encore d’ami(e)s', 'Tes ami(e)s sont les comptes que tu suis et qui te suivent aussi.');
            case _FeedTab.discover:
              return const _Message('Aucune publication pour le moment', 'Publie la première photo ou vidéo avec le bouton +.');
          }
        }
        return PageView.builder(
          scrollDirection: Axis.vertical,
          itemCount: data.videos.length,
          onPageChanged: (i) => setState(() => _current = i),
          itemBuilder: (context, i) {
            final v = data.videos[i];
            return _VideoPage(
              key: ValueKey(v['id']),
              video: v,
              active: i == _current,
              following: data.followed.contains(v['author_id']),
              stats: data.stats[v['id']],
            );
          },
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.title, this.hint);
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
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: ZapColors.ice)),
            const SizedBox(height: 6),
            Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  const _VideoPage({super.key, required this.video, required this.active, required this.following, this.stats});
  final Map<String, dynamic> video;
  final bool active;
  final bool following;
  final Map<String, dynamic>? stats;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> with SingleTickerProviderStateMixin {
  final _db = Supabase.instance.client;
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  VideoPlayerController? _player;
  EditPlayer? _ep;
  MusicPlayer? _music;
  late final EditData _data = EditData.fromJson(widget.video['edit_data']) ?? EditData.fromLegacy(widget.video);
  late bool _following = widget.following;
  bool _liked = false;
  bool _saved = false;
  bool _expanded = false;
  late int? _likes = (widget.stats?['likes'] as num?)?.toInt();
  late int? _comments = (widget.stats?['comments'] as num?)?.toInt();
  late int? _saves = (widget.stats?['saves'] as num?)?.toInt();
  late int? _shares = (widget.stats?['shares'] as num?)?.toInt();

  String get _id => widget.video['id'] as String;
  String get _me => _db.auth.currentUser!.id;
  String? get _authorId => widget.video['author_id'] as String?;
  bool get _isPhoto => widget.video['media_type'] == 'photo';
  String? get _soundKey {
    final s = widget.video['sound'] as String?;
    return _data.musicKey ?? ((s != null && s.startsWith('zap:')) ? s : null);
  }

  @override
  void initState() {
    super.initState();
    _initMedia();
    _loadState();
  }

  Future<void> _initMedia() async {
    final url = widget.video['video_url'] as String?;
    if (!_isPhoto && url != null && url.isNotEmpty) {
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      _player = player;
      try {
        await player.initialize();
        if (!mounted) return;
        final ep = EditPlayer(player, _data);
        _ep = ep;
        await ep.start(play: widget.active);
        if (_soundKey != null) await player.setVolume(_data.origVol * 0.5);
      } catch (_) {
        // La vidéo reste simplement noire si elle ne se charge pas.
      }
    }
    final sound = soundByKey(_soundKey);
    if (sound != null && mounted) {
      final m = MusicPlayer();
      _music = m;
      await m.load(sound, _data.musicKey != null ? _data.musicVol : 0.8);
      if (widget.active) await m.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _VideoPage old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      if (widget.active) {
        _player?.play();
        _music?.play();
      } else {
        _player?.pause();
        _music?.pause();
      }
    }
  }

  Future<void> _loadState() async {
    try {
      final like = await _db.from('likes').select('video_id').match({'video_id': _id, 'user_id': _me}).maybeSingle();
      final save = await _db.from('saves').select('video_id').match({'video_id': _id, 'user_id': _me}).maybeSingle();
      if (!mounted) return;
      setState(() {
        _liked = like != null;
        _saved = save != null;
      });
    } catch (_) {
      // Les boutons restent à l'état « non aimé ».
    }
  }

  Future<void> _toggle(String table, bool current) async {
    final next = !current;
    setState(() {
      if (table == 'likes') {
        _liked = next;
        if (_likes != null) _likes = _likes! + (next ? 1 : -1);
      } else {
        _saved = next;
        if (_saves != null) _saves = _saves! + (next ? 1 : -1);
      }
    });
    try {
      if (next) {
        await _db.from(table).insert({'video_id': _id, 'user_id': _me});
      } else {
        await _db.from(table).delete().match({'video_id': _id, 'user_id': _me});
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (table == 'likes') {
          _liked = current;
          if (_likes != null) _likes = _likes! + (next ? -1 : 1);
        } else {
          _saved = current;
          if (_saves != null) _saves = _saves! + (next ? -1 : 1);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Action impossible, réessaie')));
    }
  }

  Future<void> _toggleFollow() async {
    final author = _authorId;
    if (author == null) return;
    final was = _following;
    setState(() => _following = !was);
    try {
      if (was) {
        await _db.from('follows').delete().match({'follower_id': _me, 'followed_id': author});
      } else {
        await _db.from('follows').insert({'follower_id': _me, 'followed_id': author});
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _following = was);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de modifier l’abonnement')));
    }
  }

  Future<void> _share() async {
    try {
      final rows = await _db.from('groups').select('id, name');
      final groups = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      final picked = await showModalBottomSheet<Object>(
        context: context,
        backgroundColor: ZapColors.card,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(padding: EdgeInsets.all(16), child: Text('Partager', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
              ListTile(
                leading: const Icon(Icons.link, color: ZapColors.cyan),
                title: const Text('Copier le lien'),
                onTap: () => Navigator.of(ctx).pop('link'),
              ),
              for (final g in groups)
                ListTile(
                  leading: const Icon(Icons.send_outlined, color: ZapColors.cyan),
                  title: Text('Envoyer dans ${(g['name'] as String?) ?? ''}'),
                  onTap: () => Navigator.of(ctx).pop(g),
                ),
            ],
          ),
        ),
      );
      if (picked == null || !mounted) return;
      if (picked == 'link') {
        await Clipboard.setData(ClipboardData(text: (widget.video['video_url'] as String?) ?? ''));
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lien copié')));
        return;
      }
      final g = picked as Map<String, dynamic>;
      await _db.from('messages').insert({
        'group_id': g['id'],
        'sender_id': _me,
        'body': _isPhoto ? 'Regarde cette photo' : 'Regarde cette vidéo',
        'video_id': _id,
      });
      if (!mounted) return;
      setState(() {
        if (_shares != null) _shares = _shares! + 1;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Envoyée dans ${g['name']}')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Envoi impossible, réessaie')));
    }
  }

  void _openAuthor() {
    final id = _authorId;
    if (id == null) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)));
  }

  @override
  void dispose() {
    _spin.dispose();
    _ep?.dispose();
    _player?.dispose();
    _music?.dispose();
    super.dispose();
  }

  Widget _avatarWithPlus(String name) {
    return SizedBox(
      width: 58,
      height: 66,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            onTap: _openAuthor,
            child: Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: [Color(0xFFFFC14D), ZapColors.cyan, ZapColors.red, Color(0xFFFFC14D)]),
              ),
              child: Container(
                decoration: const BoxDecoration(shape: BoxShape.circle, color: ZapColors.night),
                padding: const EdgeInsets.all(2),
                child: ZapAvatar(name: name, size: 46),
              ),
            ),
          ),
          if (_authorId != _me)
            Positioned(
              bottom: 0,
              child: GestureDetector(
                onTap: _toggleFollow,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: Container(
                    key: ValueKey(_following),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _following ? ZapColors.ice : ZapColors.cyan,
                      border: Border.all(color: ZapColors.night, width: 2),
                    ),
                    child: Icon(_following ? Icons.check : Icons.add, size: 16, color: ZapColors.night),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rail(IconData icon, Color color, String label, int? count, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          child: Column(
            children: [
              Icon(icon, size: 32, color: color, shadows: zapTextShadow),
              if (count != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(countLabel(count < 0 ? 0 : count), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ZapColors.ice, shadows: zapTextShadow)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.video['profiles'] as Map<String, dynamic>?;
    final name = (profile?['name'] as String?) ?? '';
    final handle = (profile?['handle'] as String?) ?? '';
    final isVip = profile?['is_vip'] == true;
    final caption = (widget.video['caption'] as String?) ?? '';
    final url = widget.video['video_url'] as String?;
    final effect = widget.video['effect'] as String?;
    final player = _player;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final sound = soundByKey(_soundKey);
    final soundLabel = sound != null ? '${sound.title} · Zap Studio' : ((widget.video['sound'] as String?) ?? '');

    Widget background = const ColoredBox(color: ZapColors.card);
    if (_isPhoto && url != null && url.isNotEmpty) {
      background = EffectLayer(effectId: effect, child: Image.network(url, fit: BoxFit.cover, width: double.infinity, height: double.infinity));
    } else if (player != null && player.value.isInitialized) {
      background = EffectLayer(
        effectId: effect,
        child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: player.value.size.width, height: player.value.size.height, child: VideoPlayer(player))),
      );
    }

    final texts = _data.texts;
    return Stack(
      fit: StackFit.expand,
      children: [
        background,
        if (texts.isNotEmpty)
          IgnorePointer(
            child: Center(
              child: _ep == null
                  ? _overlay([for (final t in texts) t.text])
                  : ValueListenableBuilder<int>(
                      valueListenable: _ep!.outputMs,
                      builder: (context, ms, _) => _overlay([for (final t in texts) if (ms >= t.startMs && ms < t.endMs) t.text]),
                    ),
            ),
          ),
        Positioned(
          right: 10,
          bottom: bottomInset + (_isPhoto ? 20 : 78),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _avatarWithPlus(name),
              _rail(_liked ? Icons.favorite : Icons.favorite_border, _liked ? ZapColors.red : ZapColors.ice, 'Aimer', _likes, () => _toggle('likes', _liked)),
              _rail(Icons.chat_bubble_outline, ZapColors.ice, 'Commentaires', _comments, () => showCommentsSheet(context, _id)),
              _rail(_saved ? Icons.bookmark : Icons.bookmark_border, _saved ? ZapColors.cyan : ZapColors.ice, 'Enregistrer', _saves, () => _toggle('saves', _saved)),
              _rail(Icons.reply, ZapColors.ice, 'Partager', _shares, _share),
            ],
          ),
        ),
        Positioned(
          left: 14,
          right: 84,
          bottom: bottomInset + 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _openAuthor,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(handle.isEmpty ? name : handle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow)),
                    if (isVip) ...[const SizedBox(width: 6), const VipBadge()],
                  ],
                ),
              ),
              if (caption.isNotEmpty)
                GestureDetector(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: RichText(
                      maxLines: _expanded ? 8 : 2,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: const TextStyle(color: ZapColors.ice, shadows: zapTextShadow, fontSize: 14),
                        children: [
                          TextSpan(text: caption),
                          if (caption.length > 60) TextSpan(text: _expanded ? '  Voir moins' : '  Voir plus', style: const TextStyle(color: ZapColors.silver)),
                        ],
                      ),
                    ),
                  ),
                ),
              if (soundLabel.isNotEmpty && !_isPhoto || sound != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.music_note, size: 14, color: ZapColors.ice, shadows: zapTextShadow),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(soundLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: ZapColors.ice, shadows: zapTextShadow)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (!_isPhoto || sound != null)
          Positioned(
            right: 12,
            bottom: bottomInset + 8,
            child: RotationTransition(turns: _spin, child: const _Disc()),
          ),
        if (player != null && player.value.isInitialized)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset,
            height: 2,
            child: VideoProgressIndicator(
              player,
              allowScrubbing: false,
              padding: EdgeInsets.zero,
              colors: const VideoProgressColors(playedColor: ZapColors.cyan, bufferedColor: Colors.white24, backgroundColor: Colors.white10),
            ),
          ),
      ],
    );
  }

  Widget _overlay(List<String> items) {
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
}

/// Le CD de musique qui tourne en bas à droite. Un point rouge sur le bord montre la rotation.
class _Disc extends StatelessWidget {
  const _Disc();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(shape: BoxShape.circle, color: ZapColors.night, border: Border.all(color: ZapColors.silver, width: 2)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: 20, height: 20, decoration: const BoxDecoration(shape: BoxShape.circle, color: ZapColors.cyan)),
          Container(width: 5, height: 5, decoration: const BoxDecoration(shape: BoxShape.circle, color: ZapColors.night)),
          const Positioned(
            top: 2,
            child: SizedBox(width: 5, height: 5, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: ZapColors.red))),
          ),
        ],
      ),
    );
  }
}
