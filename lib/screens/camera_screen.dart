import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../effects.dart';
import '../theme.dart';
import '../widgets.dart';
import 'studio_screen.dart';

/// Ouvre la caméra en plein écran. `status: true` publie le résultat comme statut de 24 heures.
Future<void> openCamera(BuildContext context, {bool status = false}) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => Scaffold(body: CameraScreen(status: status))),
  );
}

/// La caméra : selfie par défaut, photo ou vidéo, effets, et Zap Studio pour monter une vidéo.
/// L'effet choisi est enregistré avec la publication et appliqué à l'affichage, il ne modifie pas le fichier.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, this.status = false});
  final bool status;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  bool _recording = false;
  bool _photoMode = false;
  bool _isVip = false;
  String _effect = 'normal';
  int _elapsed = 0;
  Timer? _timer;
  String? _error;

  int get _maxSeconds => widget.status ? 30 : (_isVip ? 180 : 60);

  @override
  void initState() {
    super.initState();
    _setup();
    loadIsVip().then((vip) {
      if (mounted) setState(() => _isVip = vip);
    });
  }

  Future<void> _setup() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _error = 'Aucune caméra trouvée');
        return;
      }
      final front = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      _cameraIndex = front >= 0 ? front : 0;
      await _start(_cameraIndex);
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = 'Caméra indisponible : ${e.description ?? e.code}');
    }
  }

  Future<void> _start(int index) async {
    final old = _controller;
    final controller = CameraController(_cameras[index], ResolutionPreset.high, enableAudio: true);
    setState(() => _controller = controller);
    await old?.dispose();
    await controller.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _flip() async {
    if (_cameras.length < 2 || _recording) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    try {
      await _start(_cameraIndex);
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = 'Caméra indisponible : ${e.description ?? e.code}');
    }
  }

  void _locked(ZapEffect effect) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Effet réservé aux VIP'),
        content: Text('Passe en VIP pour utiliser « ${effect.label} » et filmer jusqu’à 3 minutes.'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      if (_photoMode) {
        final file = await controller.takePicture();
        if (mounted) _openPublish(file.path, true);
        return;
      }
      if (_recording) {
        await _stopRecording();
        return;
      }
      await controller.startVideoRecording();
      _elapsed = 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        _elapsed++;
        if (_elapsed >= _maxSeconds) {
          _stopRecording();
        } else if (mounted) {
          setState(() {});
        }
      });
      if (mounted) setState(() => _recording = true);
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = 'Capture impossible : ${e.description ?? e.code}');
    }
  }

  Future<void> _stopRecording() async {
    final controller = _controller;
    if (controller == null || !_recording) return;
    _timer?.cancel();
    _timer = null;
    setState(() => _recording = false);
    try {
      final file = await controller.stopVideoRecording();
      if (mounted) _openPublish(file.path, false);
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = 'Enregistrement impossible : ${e.description ?? e.code}');
    }
  }

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final XFile? file = _photoMode
        ? await picker.pickImage(source: ImageSource.gallery)
        : await picker.pickVideo(source: ImageSource.gallery);
    if (file != null && mounted) _openPublish(file.path, _photoMode);
  }

  /// Zap Studio : choisir une vidéo de la galerie, la monter, puis la publier.
  Future<void> _openStudio() async {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    final result = await Navigator.of(context).push<StudioResult>(
      MaterialPageRoute(builder: (_) => StudioScreen(path: file.path, effect: _effect)),
    );
    if (result == null || !mounted) return;
    _openPublish(file.path, false, edit: result);
  }

  void _openPublish(String path, bool photo, {StudioResult? edit}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublishScreen(
          path: path,
          isPhoto: photo,
          effect: edit?.effect ?? _effect,
          edit: edit,
          forStatus: widget.status,
        ),
      ),
    );
  }

  String _clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return Stack(
        children: [
          Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))),
          SafeArea(child: IconButton(tooltip: 'Fermer', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close))),
        ],
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        EffectLayer(effectId: _effect, child: CameraPreview(controller)),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: ZapColors.ice, shadows: zapTextShadow),
                  ),
                  Expanded(
                    child: Center(
                      child: _recording
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: ZapColors.red, borderRadius: BorderRadius.circular(10)),
                              child: Text('${_clock(_elapsed)} / ${_clock(_maxSeconds)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            )
                          : SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(value: true, label: Text('Photo')),
                                ButtonSegment(value: false, label: Text('Vidéo')),
                              ],
                              selected: {_photoMode},
                              onSelectionChanged: (s) => setState(() => _photoMode = s.first),
                            ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Zap Studio',
                    onPressed: _recording ? null : _openStudio,
                    icon: const Icon(Icons.movie_edit, color: ZapColors.ice, shadows: zapTextShadow),
                  ),
                  IconButton(
                    tooltip: 'Retourner la caméra',
                    onPressed: _flip,
                    icon: const Icon(Icons.cameraswitch_outlined, color: ZapColors.ice, shadows: zapTextShadow),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EffectStrip(selected: _effect, isVip: _isVip, onPick: (e) => setState(() => _effect = e.id), onLocked: _locked),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton.filled(
                      tooltip: 'Galerie',
                      style: IconButton.styleFrom(backgroundColor: ZapColors.card),
                      onPressed: _recording ? null : _pickFromGallery,
                      icon: const Icon(Icons.photo_outlined, color: ZapColors.ice),
                    ),
                    Semantics(
                      button: true,
                      label: _photoMode ? 'Prendre la photo' : (_recording ? 'Arrêter' : 'Filmer'),
                      child: GestureDetector(
                        onTap: _capture,
                        child: Container(
                          width: 72,
                          height: 72,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: _photoMode ? ZapColors.ice : ZapColors.red, width: 3),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _photoMode ? ZapColors.ice : ZapColors.red,
                              shape: _recording ? BoxShape.rectangle : BoxShape.circle,
                              borderRadius: _recording ? BorderRadius.circular(10) : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// La publication : aperçu, légende, Zap Studio (vidéo), visibilité (fil) ou statut de 24 heures.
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
  List<Map<String, dynamic>> _groups = [];
  bool _isVip = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadGroups();
    loadIsVip().then((vip) {
      if (mounted) setState(() => _isVip = vip);
    });
  }

  Future<void> _loadGroups() async {
    try {
      final rows = await _db.from('groups').select('id, name');
      if (mounted) setState(() => _groups = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      // Sans groupes, seuls « public » et « amis » restent utiles.
    }
  }

  Future<void> _studio() async {
    final result = await Navigator.of(context).push<StudioResult>(
      MaterialPageRoute(builder: (_) => StudioScreen(path: widget.path, effect: _effect, initial: _edit)),
    );
    if (result != null && mounted) {
      setState(() {
        _edit = result;
        _effect = result.effect;
      });
    }
  }

  void _locked(ZapEffect e) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Effet réservé aux VIP'),
        content: Text('Passe en VIP pour utiliser « ${e.label} ».'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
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
      if (widget.forStatus) {
        await _db.from('statuses').insert({
          'author_id': uid,
          'media_url': url,
          'media_type': type,
          'caption': _caption.text.trim(),
          'effect': _effect,
        });
      } else {
        final edit = _edit;
        await _db.from('videos').insert({
          'author_id': uid,
          'caption': _caption.text.trim(),
          'video_url': url,
          'media_type': type,
          'effect': _effect,
          'sound': widget.isPhoto ? null : 'Son original',
          'visibility': _visibility,
          'group_id': _visibility == 'group' ? _groupId : null,
          if (edit != null && !widget.isPhoto) ...{
            'trim_start_ms': edit.startMs,
            'trim_end_ms': edit.endMs,
            'speed': edit.speed,
            'overlay_text': edit.text.isEmpty ? null : edit.text,
          },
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.forStatus ? 'Nouveau statut' : 'Publier')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.isPhoto)
            SizedBox(
              height: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: EffectLayer(effectId: _effect, child: Image.file(File(widget.path), fit: BoxFit.cover)),
              ),
            ),
          if (widget.isPhoto) const SizedBox(height: 12),
          if (!widget.isPhoto)
            OutlinedButton.icon(
              onPressed: _studio,
              icon: const Icon(Icons.movie_edit),
              label: Text(_edit == null ? 'Ouvrir Zap Studio (couper, vitesse, texte, effets)' : 'Modifier dans Zap Studio'),
            ),
          if (widget.isPhoto) EffectStrip(selected: _effect, isVip: _isVip, onPick: (e) => setState(() => _effect = e.id), onLocked: _locked),
          const SizedBox(height: 8),
          Text('Effet : ${effectById(_effect).label}', style: const TextStyle(color: ZapColors.silver, fontSize: 12)),
          const SizedBox(height: 12),
          TextField(
            controller: _caption,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Écris une légende… #zap', border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)), borderSide: BorderSide.none)),
          ),
          if (!widget.forStatus) ...[
            const SizedBox(height: 16),
            const Text('Qui peut voir', style: TextStyle(color: ZapColors.silver)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'public', label: Text('Public')),
                ButtonSegment(value: 'friends', label: Text('Amis')),
                ButtonSegment(value: 'group', label: Text('Groupe')),
              ],
              selected: {_visibility},
              onSelectionChanged: (s) => setState(() => _visibility = s.first),
            ),
            if (_visibility == 'group') ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _groupId,
                hint: const Text('Choisis un groupe'),
                items: [
                  for (final g in _groups) DropdownMenuItem(value: g['id'] as String, child: Text((g['name'] as String?) ?? '')),
                ],
                onChanged: (v) => setState(() => _groupId = v),
              ),
            ],
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Le statut disparaît au bout de 24 heures.', style: TextStyle(color: ZapColors.muted)),
            ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: ZapColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _publish,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(widget.forStatus ? 'Publier le statut' : 'Publier'),
          ),
        ],
      ),
    );
  }
}
