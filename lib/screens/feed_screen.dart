import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../effects.dart';
import '../theme.dart';
import '../widgets.dart';
import 'comments_sheet.dart';
import 'profile_screen.dart';

/// Le fil : vidéos et photos en défilement vertical, aimer, commenter, enregistrer, partager, CD de musique.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _db = Supabase.instance.client;
  late final Future<List<Map<String, dynamic>>> _videos = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await _db
        .from('videos')
        .select('id, author_id, caption, sound, video_url, media_type, effect, profiles(name, handle, is_vip)')
        .order('created_at', ascending: false)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _videos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Impossible de charger le fil'));
        }
        final videos = snapshot.data ?? [];
        if (videos.isEmpty) {
          return const Center(child: Text('Aucune publication pour le moment'));
        }
        return PageView.builder(
          scrollDirection: Axis.vertical,
          itemCount: videos.length,
          itemBuilder: (context, i) => _VideoPage(key: ValueKey(videos[i]['id']), video: videos[i]),
        );
      },
    );
  }
}

class _VideoPage extends StatefulWidget {
  const _VideoPage({super.key, required this.video});
  final Map<String, dynamic> video;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> with SingleTickerProviderStateMixin {
  final _db = Supabase.instance.client;
  late final AnimationController _spin =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  VideoPlayerController? _player;
  bool _liked = false;
  bool _saved = false;

  String get _id => widget.video['id'] as String;
  String get _me => _db.auth.currentUser!.id;
  bool get _isPhoto => widget.video['media_type'] == 'photo';

  @override
  void initState() {
    super.initState();
    final url = widget.video['video_url'] as String?;
    if (!_isPhoto && url != null && url.isNotEmpty) {
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      _player = player;
      player.initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        player
          ..setLooping(true)
          ..play();
      });
    }
    _loadState();
  }

  Future<void> _loadState() async {
    final like = await _db.from('likes').select('video_id').match({'video_id': _id, 'user_id': _me}).maybeSingle();
    final save = await _db.from('saves').select('video_id').match({'video_id': _id, 'user_id': _me}).maybeSingle();
    if (!mounted) return;
    setState(() {
      _liked = like != null;
      _saved = save != null;
    });
  }

  Future<void> _toggle(String table, bool current) async {
    final next = !current;
    setState(() {
      if (table == 'likes') {
        _liked = next;
      } else {
        _saved = next;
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
        } else {
          _saved = current;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Action impossible, réessaie')),
      );
    }
  }

  Future<void> _share() async {
    try {
      final rows = await _db.from('groups').select('id, name');
      final groups = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      if (groups.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tu n’as pas encore de groupe')),
        );
        return;
      }
      final picked = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        backgroundColor: ZapColors.card,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Envoyer dans', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              for (final g in groups)
                ListTile(
                  leading: const Icon(Icons.send_outlined, color: ZapColors.cyan),
                  title: Text((g['name'] as String?) ?? ''),
                  onTap: () => Navigator.of(ctx).pop(g),
                ),
            ],
          ),
        ),
      );
      if (picked == null) return;
      await _db.from('messages').insert({
        'group_id': picked['id'],
        'sender_id': _me,
        'body': _isPhoto ? 'Regarde cette photo' : 'Regarde cette vidéo',
        'video_id': _id,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Envoyée dans ${picked['name']}')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Envoi impossible, réessaie')),
      );
    }
  }

  void _openAuthor() {
    final authorId = widget.video['author_id'] as String?;
    if (authorId == null) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: authorId)));
  }

  @override
  void dispose() {
    _spin.dispose();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.video['profiles'] as Map<String, dynamic>?;
    final handle = (profile?['handle'] as String?) ?? '';
    final isVip = profile?['is_vip'] == true;
    final caption = (widget.video['caption'] as String?) ?? '';
    final sound = (widget.video['sound'] as String?) ?? '';
    final url = widget.video['video_url'] as String?;
    final effect = widget.video['effect'] as String?;
    final player = _player;

    Widget background = const ColoredBox(color: ZapColors.blue);
    if (_isPhoto && url != null && url.isNotEmpty) {
      background = EffectLayer(
        effectId: effect,
        child: Image.network(url, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
      );
    } else if (player != null && player.value.isInitialized) {
      background = EffectLayer(
        effectId: effect,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: player.value.size.width,
            height: player.value.size.height,
            child: VideoPlayer(player),
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        background,
        Positioned(
          right: 12,
          bottom: _isPhoto ? 24 : 96,
          child: Column(
            children: [
              _RailButton(
                icon: _liked ? Icons.favorite : Icons.favorite_border,
                color: _liked ? ZapColors.red : ZapColors.ice,
                label: 'Aimer',
                onTap: () => _toggle('likes', _liked),
              ),
              const SizedBox(height: 16),
              _RailButton(
                icon: Icons.chat_bubble_outline,
                color: ZapColors.ice,
                label: 'Commentaires',
                onTap: () => showCommentsSheet(context, _id),
              ),
              const SizedBox(height: 16),
              _RailButton(
                icon: _saved ? Icons.bookmark : Icons.bookmark_border,
                color: _saved ? ZapColors.cyan : ZapColors.ice,
                label: 'Enregistrer',
                onTap: () => _toggle('saves', _saved),
              ),
              const SizedBox(height: 16),
              _RailButton(
                icon: Icons.send_outlined,
                color: ZapColors.ice,
                label: 'Partager',
                onTap: _share,
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 90,
          bottom: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _openAuthor,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('@$handle', style: const TextStyle(fontWeight: FontWeight.w600, color: ZapColors.ice)),
                    if (isVip) ...[const SizedBox(width: 6), const VipBadge()],
                  ],
                ),
              ),
              if (caption.isNotEmpty) Text(caption, style: const TextStyle(color: ZapColors.silver)),
              const SizedBox(height: 6),
              if (sound.isNotEmpty && !_isPhoto)
                Row(
                  children: [
                    const Icon(Icons.music_note, size: 14, color: ZapColors.cyan),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(sound, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: ZapColors.ice)),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (!_isPhoto)
          Positioned(
            right: 12,
            bottom: 20,
            child: RotationTransition(turns: _spin, child: const _Disc()),
          ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({required this.icon, required this.color, required this.label, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        child: Icon(icon, size: 30, color: color),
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
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ZapColors.night,
        border: Border.all(color: ZapColors.silver, width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: ZapColors.cyan),
          ),
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: ZapColors.night),
          ),
          const Positioned(
            top: 2,
            child: SizedBox(
              width: 5,
              height: 5,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: ZapColors.red)),
            ),
          ),
        ],
      ),
    );
  }
}
