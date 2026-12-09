import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../effects.dart';
import '../theme.dart';
import '../widgets.dart';
import 'follow_list_screen.dart';

/// Un profil : le sien (sans `userId`) ou celui d'une autre personne.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.userId, this.standalone = false});
  final String? userId;
  final bool standalone;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _db = Supabase.instance.client;
  late final String _uid = widget.userId ?? _me;
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _videos = [];
  int _followers = 0;
  int _following = 0;
  int _likes = 0;
  bool _isFollowing = false;
  bool _loading = true;
  String? _error;

  String get _me => _db.auth.currentUser!.id;
  bool get _mine => _uid == _me;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await _db.from('profiles').select().eq('id', _uid).single();
      final videos = await _db
          .from('videos')
          .select('id, caption, video_url, media_type, effect')
          .eq('author_id', _uid)
          .order('created_at', ascending: false);
      final followers = await _db.from('follows').select('follower_id').eq('followed_id', _uid).count(CountOption.exact);
      final following = await _db.from('follows').select('followed_id').eq('follower_id', _uid).count(CountOption.exact);
      final likes = await _db
          .from('likes')
          .select('video_id, videos!inner(author_id)')
          .eq('videos.author_id', _uid)
          .count(CountOption.exact);
      var isFollowing = false;
      if (!_mine) {
        final row = await _db.from('follows').select('follower_id').match({'follower_id': _me, 'followed_id': _uid}).maybeSingle();
        isFollowing = row != null;
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _videos = List<Map<String, dynamic>>.from(videos);
        _followers = followers.count;
        _following = following.count;
        _likes = likes.count;
        _isFollowing = isFollowing;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger le profil';
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    final was = _isFollowing;
    setState(() {
      _isFollowing = !was;
      _followers += was ? -1 : 1;
    });
    try {
      if (was) {
        await _db.from('follows').delete().match({'follower_id': _me, 'followed_id': _uid});
      } else {
        await _db.from('follows').insert({'follower_id': _me, 'followed_id': _uid});
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isFollowing = was;
        _followers += was ? 1 : -1;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de modifier l’abonnement')),
      );
    }
  }

  Future<void> _edit() async {
    final profile = _profile;
    if (profile == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditProfileScreen(profile: profile)),
    );
    if (changed == true) await _load();
  }

  void _openList(bool followers) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FollowListScreen(userId: _uid, followers: followers)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null || _profile == null) {
      body = Center(child: Text(_error ?? 'Profil introuvable'));
    } else {
      body = _content(_profile!);
    }
    return Scaffold(
      appBar: (widget.userId == null && !widget.standalone) ? null : AppBar(),
      body: SafeArea(child: body),
    );
  }

  Widget _content(Map<String, dynamic> p) {
    final name = (p['name'] as String?) ?? '';
    final handle = (p['handle'] as String?) ?? '';
    final bio = (p['bio'] as String?) ?? '';
    final vip = p['is_vip'] == true;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: vip ? ZapColors.cyan : ZapColors.silver, width: 2),
            ),
            child: const CircleAvatar(backgroundColor: ZapColors.silver),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
            if (vip) ...[const SizedBox(width: 8), const VipBadge()],
          ],
        ),
        if (handle.isNotEmpty)
          Text('@$handle', textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.muted)),
        if (_mine && p['account_code'] != null)
          Center(
            child: TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: p['account_code'] as String));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié')));
              },
              icon: const Icon(Icons.copy, size: 14),
              label: Text('Mon code : ${p['account_code']}'),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Stat(value: _following, label: 'Abonnements', onTap: () => _openList(false)),
            _Stat(value: _followers, label: 'Abonnés', onTap: () => _openList(true)),
            _Stat(value: _likes, label: 'J’aime'),
          ],
        ),
        const SizedBox(height: 14),
        if (_mine)
          OutlinedButton(onPressed: _edit, child: const Text('Modifier le profil'))
        else
          FilledButton(
            onPressed: _toggleFollow,
            style: _isFollowing ? FilledButton.styleFrom(backgroundColor: ZapColors.card, foregroundColor: ZapColors.ice) : null,
            child: Text(_isFollowing ? 'Abonné' : 'Suivre'),
          ),
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(bio, textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.silver)),
        ],
        if (_mine && !vip) ...[const SizedBox(height: 16), const _VipCard()],
        if (_mine) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _db.auth.signOut(),
            child: const Text('Se déconnecter'),
          ),
        ],
        const SizedBox(height: 16),
        if (_videos.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Aucune publication', style: TextStyle(color: ZapColors.muted))),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.75,
            ),
            itemCount: _videos.length,
            itemBuilder: (context, i) => _tile(_videos[i]),
          ),
      ],
    );
  }

  Widget _tile(Map<String, dynamic> v) {
    final url = v['video_url'] as String?;
    if (v['media_type'] == 'photo' && url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: EffectLayer(
          effectId: v['effect'] as String?,
          child: Image.network(url, fit: BoxFit.cover),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: const ColoredBox(
        color: ZapColors.card,
        child: Center(child: Icon(Icons.play_arrow, color: ZapColors.cyan)),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.onTap});
  final int value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text(label, style: const TextStyle(fontSize: 11, color: ZapColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// La carte qui présente l'offre VIP. L'achat n'est pas encore branché (voir le README).
class _VipCard extends StatelessWidget {
  const _VipCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ZapColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ZapColors.cyan.withAlpha(128)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Text('Zap VIP', style: TextStyle(fontWeight: FontWeight.w600)), SizedBox(width: 8), VipBadge()]),
          SizedBox(height: 8),
          Text('Effets exclusifs pour tes selfies, photos et vidéos, vidéos jusqu’à 3 minutes et badge VIP sur ton profil.',
              style: TextStyle(color: ZapColors.silver, fontSize: 13)),
          SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: null, child: Text('Bientôt disponible'))),
        ],
      ),
    );
  }
}

/// Modifier son nom, son pseudo et sa bio.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _db = Supabase.instance.client;
  late final _name = TextEditingController(text: (widget.profile['name'] as String?) ?? '');
  late final _handle = TextEditingController(text: (widget.profile['handle'] as String?) ?? '');
  late final _bio = TextEditingController(text: (widget.profile['bio'] as String?) ?? '');
  late final _phone = TextEditingController(text: (widget.profile['phone'] as String?) ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _bio.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final handle = _handle.text.trim().toLowerCase();
    if (name.isEmpty) {
      setState(() => _error = 'Entre ton nom');
      return;
    }
    if (!RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(handle)) {
      setState(() => _error = 'Le pseudo fait 3 à 20 caractères : lettres, chiffres, point ou tiret bas');
      return;
    }
    final phone = _phone.text.replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.isNotEmpty && !RegExp(r'^\+?[0-9]{8,15}$').hasMatch(phone)) {
      setState(() => _error = 'Le numéro doit avoir 8 à 15 chiffres, avec le + du pays');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _db.from('profiles').update({'name': name, 'handle': handle, 'bio': _bio.text.trim(), 'phone': phone.isEmpty ? null : phone}).eq('id', _db.auth.currentUser!.id);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (mounted) setState(() => _error = e.code == '23505' ? 'Ce pseudo ou ce numéro est déjà pris' : 'Enregistrement impossible, réessaie');
    } catch (_) {
      if (mounted) setState(() => _error = 'Enregistrement impossible, réessaie');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Modifier le profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nom')),
          const SizedBox(height: 12),
          TextField(controller: _handle, decoration: const InputDecoration(hintText: 'Pseudo (sans @)')),
          const SizedBox(height: 12),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Numéro de téléphone (+243…), pour qu’on te retrouve')),
          const SizedBox(height: 12),
          TextField(controller: _bio, maxLines: 3, decoration: const InputDecoration(hintText: 'Bio')),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}
