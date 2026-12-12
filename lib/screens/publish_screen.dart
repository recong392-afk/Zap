import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../effects.dart';
import '../theme.dart';
import 'studio_screen.dart';

/// Zap Studio depuis la galerie : choisir une vidéo, la monter, puis la publier.
Future<void> openStudioFromGallery(BuildContext context, {bool status = false}) async {
  final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
  if (file == null || !context.mounted) return;
  final result = await Navigator.of(context).push<StudioResult>(
    MaterialPageRoute(builder: (_) => StudioScreen(path: file.path)),
  );
  if (result == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PublishScreen(path: file.path, isPhoto: false, effect: result.effect, edit: result, forStatus: status || result.asStatus),
    ),
  );
}

/// La publication : aperçu, description, hashtags, visibilité, options, puis « Publier ».
class PublishScreen extends StatefulWidget {
  const PublishScreen({super.key, required this.path, this.isPhoto = false, this.effect = 'normal', this.edit, this.forStatus = false});
  final String path;
  final bool isPhoto;
  final String effect;
  final StudioResult? edit;
  final bool forStatus;

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  final _db = Supabase.instance.client;
  final _caption = TextEditingController();
  late String _effect = widget.effect;
  late StudioResult? _edit = widget.edit;
  String _visibility = 'public';
  String? _groupId;
  String _groupName = '';
  bool _busy = false;
  String? _error;

  void _insert(String mark) {
    final t = _caption.text;
    final glue = (t.isEmpty || t.endsWith(' ') || t.endsWith('\n')) ? '' : ' ';
    final next = '$t$glue$mark';
    _caption.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: next.length));
  }

  String get _visibilityLabel {
    switch (_visibility) {
      case 'friends':
        return 'Seuls tes amis peuvent voir cette publication';
      case 'group':
        return _groupName.isEmpty ? 'Seul un groupe peut voir cette publication' : 'Seul le groupe « $_groupName » peut voir cette publication';
      default:
        return 'Tout le monde peut voir cette publication';
    }
  }

  Future<void> _chooseVisibility() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ZapColors.card,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.public), title: const Text('Tout le monde'), onTap: () => Navigator.of(ctx).pop('public')),
            ListTile(leading: const Icon(Icons.people_outline), title: const Text('Amis'), onTap: () => Navigator.of(ctx).pop('friends')),
            ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('Un groupe'), onTap: () => Navigator.of(ctx).pop('group')),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice != 'group') {
      setState(() {
        _visibility = choice;
        _groupId = null;
        _groupName = '';
      });
      return;
    }
    try {
      final rows = await _db.from('groups').select('id, name');
      final groups = List<Map<String, dynamic>>.from(rows);
      if (!mounted) return;
      if (groups.isEmpty) {
        setState(() => _error = 'Tu n’as pas encore de groupe');
        return;
      }
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Choisis un groupe'),
          children: [
            for (final g in groups) SimpleDialogOption(onPressed: () => Navigator.of(ctx).pop(g), child: Text((g['name'] as String?) ?? '')),
          ],
        ),
      );
      if (picked != null && mounted) {
        setState(() {
          _visibility = 'group';
          _groupId = picked['id'] as String;
          _groupName = (picked['name'] as String?) ?? '';
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de charger tes groupes');
    }
  }

  void _moreOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ZapColors.card,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.movie_edit),
              title: const Text('Modifier dans Zap Studio'),
              subtitle: Text('Effet : ${effectById(_effect).label}', style: const TextStyle(color: ZapColors.muted)),
              onTap: () async {
                Navigator.of(ctx).pop();
                final result = await Navigator.of(context).push<StudioResult>(
                  MaterialPageRoute(builder: (_) => StudioScreen(path: widget.path, isPhoto: widget.isPhoto, effect: _effect, initial: _edit)),
                );
                if (result != null && mounted) {
                  setState(() {
                    _edit = result;
                    _effect = result.effect;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _publish() async {
    if (!widget.forStatus && _visibility == 'group' && _groupId == null) {
      setState(() => _error = 'Choisis un groupe');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final uid = _db.auth.currentUser!.id;
      final ext = widget.path.split('.').last;
      final objectPath = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await _db.storage.from('videos').upload(objectPath, File(widget.path));
      final url = _db.storage.from('videos').getPublicUrl(objectPath);
      final type = widget.isPhoto ? 'photo' : 'video';
      final edit = _edit;
      if (widget.forStatus) {
        await _db.from('statuses').insert({
          'author_id': uid,
          'media_url': url,
          'media_type': type,
          'caption': _caption.text.trim(),
          'effect': _effect,
          if (edit != null) 'edit_data': edit.data.toJson(),
        });
      } else {
        await _db.from('videos').insert({
          'author_id': uid,
          'caption': _caption.text.trim(),
          'video_url': url,
          'media_type': type,
          'effect': _effect,
          'sound': edit?.data.musicKey ?? (widget.isPhoto ? null : 'Son original'),
          'visibility': _visibility,
          'group_id': _visibility == 'group' ? _groupId : null,
          if (edit != null) 'edit_data': edit.data.toJson(),
        });
      }
      messenger.showSnackBar(SnackBar(content: Text(widget.forStatus ? 'Statut publié' : (widget.isPhoto ? 'Photo publiée' : 'Vidéo publiée'))));
      navigator.popUntil((r) => r.isFirst);
    } catch (_) {
      if (mounted) setState(() => _error = 'Publication impossible, réessaie');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noun = widget.isPhoto ? 'photo' : 'vidéo';
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 84,
                      height: 112,
                      child: widget.isPhoto
                          ? EffectLayer(effectId: _effect, child: Image.file(File(widget.path), fit: BoxFit.cover))
                          : const ColoredBox(color: ZapColors.card, child: Center(child: Icon(Icons.play_arrow, color: ZapColors.cyan, size: 36))),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _caption,
                  minLines: 4,
                  maxLines: null,
                  style: const TextStyle(fontSize: 17),
                  decoration: InputDecoration(
                    hintText: 'Décris ta $noun',
                    filled: false,
                    border: InputBorder.none,
                  ),
                ),
                Row(
                  children: [
                    ActionChip(avatar: const Icon(Icons.tag, size: 18), label: const Text('Hashtags'), onPressed: () => _insert('#')),
                    const SizedBox(width: 8),
                    ActionChip(avatar: const Icon(Icons.alternate_email, size: 18), label: const Text('Amis'), onPressed: () => _insert('@')),
                  ],
                ),
                const Divider(height: 28),
                if (!widget.forStatus)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(_visibility == 'public' ? Icons.public : (_visibility == 'friends' ? Icons.people_outline : Icons.groups_outlined)),
                    title: Text(_visibilityLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right, color: ZapColors.muted),
                    onTap: _chooseVisibility,
                  )
                else
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.timelapse),
                    title: Text('Ton statut disparaît au bout de 24 heures', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.more_horiz),
                  title: const Text('Plus d’options', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right, color: ZapColors.muted),
                  onTap: _moreOptions,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _publish,
                  style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(widget.forStatus ? 'Publier le statut' : 'Publier', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
