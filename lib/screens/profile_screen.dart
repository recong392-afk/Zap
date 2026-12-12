import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../effects.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'chats_screen.dart';
import 'follow_list_screen.dart';
import 'publish_screen.dart';
import 'search_screen.dart';

/// Un profil : le sien (sans `userId`) ou celui d'une autre personne.
/// Mise en page : avatar avec +, nom, boutons, statistiques, bio, onglets (publications, favoris, aimées, privées) et grille.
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
  final Map<int, List<Map<String, dynamic>>> _items = {};
  int _followers = 0;
  int _following = 0;
  int _likes = 0;
  int _tab = 0;
  bool _isFollowing = false;
  bool _loading = true;
  bool _tabLoading = false;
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
      final followers = await _db.from('follows').select('follower_id').eq('followed_id', _uid).count(CountOption.exact);
      final following = await _db.from('follows').select('followed_id').eq('follower_id', _uid).count(CountOption.exact);
      final likes = await _db.from('likes').select('video_id, videos!inner(author_id)').eq('videos.author_id', _uid).count(CountOption.exact);
      var isFollowing = false;
      if (!_mine) {
        final row = await _db.from('follows').select('follower_id').match({'follower_id': _me, 'followed_id': _uid}).maybeSingle();
        isFollowing = row != null;
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _followers = followers.count;
        _following = following.count;
        _likes = likes.count;
        _isFollowing = isFollowing;
        _loading = false;
      });
      await _loadTab(_tab);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Impossible de charger le profil';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadTab(int t) async {
    setState(() => _tabLoading = true);
    const cols = 'id, caption, video_url, media_type, effect';
    try {
      List<Map<String, dynamic>> list;
      if (t == 0) {
        list = List<Map<String, dynamic>>.from(await _db.from('videos').select(cols).eq('author_id', _uid).order('created_at', ascending: false));
      } else if (t == 3) {
        list = List<Map<String, dynamic>>.from(
            await _db.from('videos').select(cols).eq('author_id', _uid).neq('visibility', 'public').order('created_at', ascending: false));
      } else {
        final table = t == 1 ? 'saves' : 'likes';
        final rows = await _db.from(table).select('videos!video_id($cols)').eq('user_id', _me);
        list = [for (final r in rows) if (r['videos'] != null) Map<String, dynamic>.from(r['videos'] as Map)];
      }
      if (mounted) setState(() => _items[t] = list);
    } catch (_) {
      if (mounted) setState(() => _items[t] = []);
    } finally {
      if (mounted) setState(() => _tabLoading = false);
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de modifier l’abonnement')));
    }
  }

  Future<void> _edit() async {
    final profile = _profile;
    if (profile == null) return;
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditProfileScreen(profile: profile)));
    if (changed == true) await _load();
  }

  void _openList(bool followers) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FollowListScreen(userId: _uid, followers: followers)));
  }

  void _showCode() {
    final code = _profile?['account_code'] as String?;
    if (code == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mon code Zap'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(code, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 3, color: ZapColors.cyan)),
            const SizedBox(height: 8),
            const Text('Partage ce code pour qu’on t’ajoute dans les discussions.', textAlign: TextAlign.center, style: TextStyle(color: ZapColors.muted)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié')));
            },
            child: const Text('Copier'),
          ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fermer')),
        ],
      ),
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
      appBar: AppBar(
        actions: [
          if (_mine) ...[
            IconButton(
              tooltip: 'Trouver des personnes',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
              icon: const Icon(Icons.person_add_alt_1_outlined),
            ),
            PopupMenuButton<String>(
              tooltip: 'Menu',
              onSelected: (v) {
                if (v == 'code') _showCode();
                if (v == 'logout') {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  _db.auth.signOut();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'code', child: Text('Mon code')),
                PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
              ],
            ),
          ],
        ],
      ),
      body: body,
    );
  }

  Widget _content(Map<String, dynamic> p) {
    final name = (p['name'] as String?) ?? '';
    final handle = (p['handle'] as String?) ?? '';
    final bio = (p['bio'] as String?) ?? '';
    final vip = p['is_vip'] == true;
    final tabs = _mine ? const [Icons.grid_on, Icons.bookmark_border, Icons.favorite_border, Icons.lock_outline] : const [Icons.grid_on];
    final items = _items[_tab] ?? [];
    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ZapAvatar(name: name, size: 104, ring: vip ? ZapColors.cyan : ZapColors.line),
              if (_mine)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: GestureDetector(
                    onTap: () => openCamera(context, status: true),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: ZapColors.cyan, border: Border.all(color: ZapColors.night, width: 3)),
                      child: const Icon(Icons.add, size: 20, color: ZapColors.night),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            if (vip) ...[const SizedBox(width: 8), const VipBadge()],
          ],
        ),
        if (handle.isNotEmpty) Text('@$handle', textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.muted)),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Stat(value: _following, label: 'Suivis', onTap: () => _openList(false)),
            _Stat(value: _followers, label: 'Followers', onTap: () => _openList(true)),
            _Stat(value: _likes, label: 'J’aime'),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _mine
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Modifier le profil'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _showCode,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Icon(Icons.qr_code_2),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _toggleFollow,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: _isFollowing ? ZapColors.card : ZapColors.cyan,
                          foregroundColor: _isFollowing ? ZapColors.ice : ZapColors.night,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(_isFollowing ? 'Abonné' : 'Suivre'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(partnerId: _uid, title: name))),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        child: const Text('Message'),
                      ),
                    ),
                  ],
                ),
        ),
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(bio, textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.silver))),
        ],
        if (_mine) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: _Pill(icon: Icons.movie_edit, label: 'Zap Studio', onTap: () => openStudioFromGallery(context))),
                const SizedBox(width: 8),
                Expanded(
                  child: _Pill(
                    icon: Icons.bookmark_border,
                    label: 'Mes favoris',
                    onTap: () {
                      setState(() => _tab = 1);
                      _loadTab(1);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (!vip) ...[const SizedBox(height: 14), const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _VipCard())],
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () {
                    setState(() => _tab = i);
                    _loadTab(i);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _tab == i ? ZapColors.cyan : ZapColors.line, width: 2))),
                    child: Icon(tabs[i], color: _tab == i ? ZapColors.ice : ZapColors.muted),
                  ),
                ),
              ),
          ],
        ),
        if (_tabLoading && items.isEmpty)
          const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
        else if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(_emptyText(), textAlign: TextAlign.center, style: const TextStyle(color: ZapColors.muted))),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 2),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.75),
            itemCount: items.length,
            itemBuilder: (context, i) => _tile(items[i]),
          ),
      ],
    );
  }

  String _emptyText() {
    switch (_tab) {
      case 1:
        return 'Les publications que tu enregistres apparaissent ici.';
      case 2:
        return 'Les publications que tu aimes apparaissent ici.';
      case 3:
        return 'Tes publications réservées à tes amis ou à un groupe apparaissent ici.';
      default:
        return 'Aucune publication pour le moment.';
    }
  }

  Widget _tile(Map<String, dynamic> v) {
    final url = v['video_url'] as String?;
    final photo = v['media_type'] == 'photo' && url != null && url.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo)
            EffectLayer(effectId: v['effect'] as String?, child: Image.network(url, fit: BoxFit.cover))
          else
            const ColoredBox(color: ZapColors.card, child: Center(child: Icon(Icons.play_arrow, color: ZapColors.cyan, size: 34))),
          Positioned(
            left: 6,
            bottom: 6,
            child: Icon(photo ? Icons.photo_outlined : Icons.play_arrow_outlined, size: 18, color: ZapColors.ice, shadows: zapTextShadow),
          ),
        ],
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            Text(countLabel(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(fontSize: 12, color: ZapColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 46,
        decoration: BoxDecoration(color: ZapColors.card, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: ZapColors.cyan),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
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
      decoration: BoxDecoration(color: ZapColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: ZapColors.cyan.withAlpha(128))),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Text('Zap VIP', style: TextStyle(fontWeight: FontWeight.w700)), SizedBox(width: 8), VipBadge()]),
          SizedBox(height: 8),
          Text('8 effets animés exclusifs, vidéos jusqu’à 3 minutes et badge VIP sur ton profil.', style: TextStyle(color: ZapColors.silver, fontSize: 13)),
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
