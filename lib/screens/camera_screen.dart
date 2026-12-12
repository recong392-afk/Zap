import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../effects.dart';
import '../sounds.dart';
import '../theme.dart';
import '../widgets.dart';
import 'publish_screen.dart';
import 'studio_screen.dart';

/// Ouvre la caméra en plein écran. `status: true` publie le résultat comme statut de 24 heures.
Future<void> openCamera(BuildContext context, {bool status = false}) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => Scaffold(body: CameraScreen(status: status))),
  );
}

enum _Mode { min3, s60, s15, photo }

/// La caméra : Sons, outils à droite (retourner, flash, minuterie, vitesse, filtres, micro),
/// durées (3 min, 60 s, 15 s, Photo), Effets, bouton de capture et Importer.
/// Après la capture, on passe dans Zap Studio puis à la publication.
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
  _Mode _mode = _Mode.s60;
  bool _recording = false;
  bool _isVip = false;
  bool _audio = true;
  bool _flash = false;
  bool _showEffects = false;
  int _timerSeconds = 0; // 0, 3 ou 10
  int _countdown = 0;
  double _speed = 1;
  String _effect = 'normal';
  String? _musicKey;
  int _elapsed = 0;
  Timer? _timer;
  String? _error;

  bool get _photo => _mode == _Mode.photo;
  int get _maxSeconds {
    final base = _mode == _Mode.min3 ? 180 : (_mode == _Mode.s60 ? 60 : 15);
    return widget.status && base > 30 ? 30 : base;
  }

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
    final controller = CameraController(_cameras[index], ResolutionPreset.high, enableAudio: _audio);
    setState(() => _controller = controller);
    await old?.dispose();
    await controller.initialize();
    if (_flash) {
      try {
        await controller.setFlashMode(FlashMode.torch);
      } catch (_) {
        // Pas de flash sur cette caméra.
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = 'Caméra indisponible : ${e.description ?? e.code}');
    }
  }

  Future<void> _flip() async {
    if (_cameras.length < 2 || _recording) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _guard(() => _start(_cameraIndex));
  }

  Future<void> _toggleFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final next = !_flash;
    try {
      await c.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flash = next);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cette caméra n’a pas de flash')));
    }
  }

  Future<void> _toggleAudio() async {
    if (_recording) return;
    setState(() => _audio = !_audio);
    await _guard(() => _start(_cameraIndex));
  }

  void _cycleTimer() => setState(() => _timerSeconds = _timerSeconds == 0 ? 3 : (_timerSeconds == 3 ? 10 : 0));

  void _cycleSpeed() {
    const speeds = [1.0, 0.5, 1.5, 2.0];
    setState(() => _speed = speeds[(speeds.indexOf(_speed) + 1) % speeds.length]);
  }

  void _pickMode(_Mode m) {
    if (_recording) return;
    if (m == _Mode.min3 && !_isVip) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Réservé aux VIP'),
          content: const Text('Filmer jusqu’à 3 minutes est réservé aux comptes VIP.'),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
        ),
      );
      return;
    }
    setState(() => _mode = m);
  }

  void _locked(ZapEffect effect) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Effet réservé aux VIP'),
        content: Text('Passe en VIP pour utiliser « ${effect.label} », une animation créée pour Zap.'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _pickSound() async {
    final choice = await showSoundsSheet(context, selected: _musicKey);
    if (choice == null || !mounted) return;
    setState(() => _musicKey = choice.isEmpty ? null : choice);
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _countdown > 0) return;
    if (_recording) {
      await _stopRecording();
      return;
    }
    if (_timerSeconds > 0) {
      setState(() => _countdown = _timerSeconds);
      while (_countdown > 0 && mounted) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        setState(() => _countdown--);
      }
      if (!mounted) return;
    }
    await _guard(() async {
      if (_photo) {
        final file = await controller.takePicture();
        if (mounted) _edit(file.path, true);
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
    });
  }

  Future<void> _stopRecording() async {
    final controller = _controller;
    if (controller == null || !_recording) return;
    _timer?.cancel();
    _timer = null;
    setState(() => _recording = false);
    await _guard(() async {
      final file = await controller.stopVideoRecording();
      if (mounted) _edit(file.path, false);
    });
  }

  Future<void> _import() async {
    final picker = ImagePicker();
    final XFile? file = _photo ? await picker.pickImage(source: ImageSource.gallery) : await picker.pickVideo(source: ImageSource.gallery);
    if (file != null && mounted) _edit(file.path, _photo);
  }

  /// Capture → Zap Studio → publication.
  Future<void> _edit(String path, bool photo) async {
    final result = await Navigator.of(context).push<StudioResult>(
      MaterialPageRoute(builder: (_) => StudioScreen(path: path, isPhoto: photo, effect: _effect, speed: _speed, musicKey: _musicKey)),
    );
    if (result == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublishScreen(path: path, isPhoto: photo, effect: result.effect, edit: result, forStatus: widget.status || result.asStatus),
      ),
    );
  }

  String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap, {bool active = false}) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: SizedBox(
            width: 64,
            child: Column(
              children: [
                Icon(icon, size: 28, color: active ? ZapColors.cyan : ZapColors.ice, shadows: zapTextShadow),
                const SizedBox(height: 3),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: ZapColors.ice, shadows: zapTextShadow)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeLabel(String label, _Mode m) {
    final selected = _mode == m;
    return GestureDetector(
      onTap: () => _pickMode(m),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(color: selected ? ZapColors.ice : Colors.transparent, borderRadius: BorderRadius.circular(20)),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? ZapColors.night : ZapColors.ice,
            shadows: selected ? null : zapTextShadow,
          ),
        ),
      ),
    );
  }

  Widget _tile(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: _recording ? null : onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: ZapColors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: ZapColors.line)),
            child: Icon(icon, color: ZapColors.cyan),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, color: ZapColors.ice, shadows: zapTextShadow)),
        ],
      ),
    );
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
          child: Column(
            children: [
              Padding(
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
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(color: ZapColors.red, borderRadius: BorderRadius.circular(12)),
                                child: Text('${_clock(_elapsed)} / ${_clock(_maxSeconds)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              )
                            : GestureDetector(
                                onTap: _pickSound,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(22)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.music_note, size: 18, color: ZapColors.ice),
                                      const SizedBox(width: 6),
                                      Text(soundByKey(_musicKey)?.title ?? 'Sons', style: const TextStyle(fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _tool(Icons.flip_camera_android, 'Retourner', _flip),
                        _tool(_flash ? Icons.flash_on : Icons.flash_off, _flash ? 'Activé' : 'Désactivé', _toggleFlash, active: _flash),
                        _tool(Icons.timer_outlined, _timerSeconds == 0 ? 'Minuterie' : '${_timerSeconds}s', _cycleTimer, active: _timerSeconds > 0),
                        _tool(Icons.speed, '${_speed}x', _cycleSpeed, active: _speed != 1),
                        _tool(Icons.filter_vintage_outlined, 'Filtres', () => setState(() => _showEffects = !_showEffects), active: _showEffects || _effect != 'normal'),
                        _tool(_audio ? Icons.mic : Icons.mic_off, 'Micro', _toggleAudio, active: !_audio),
                      ],
                    ),
                  ),
                ),
              ),
              if (_showEffects)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: EffectStrip(selected: _effect, isVip: _isVip, onPick: (e) => setState(() => _effect = e.id), onLocked: _locked),
                ),
              if (!_recording)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _modeLabel('3 min', _Mode.min3),
                    _modeLabel('60 s', _Mode.s60),
                    _modeLabel('15 s', _Mode.s15),
                    _modeLabel('Photo', _Mode.photo),
                  ],
                ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _tile(Icons.auto_awesome, 'Effets', () => setState(() => _showEffects = !_showEffects)),
                    Semantics(
                      button: true,
                      label: _photo ? 'Prendre la photo' : (_recording ? 'Arrêter' : 'Filmer'),
                      child: GestureDetector(
                        onTap: _capture,
                        child: Container(
                          width: 78,
                          height: 78,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ZapColors.ice, width: 4)),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            decoration: BoxDecoration(
                              color: _recording || !_photo ? ZapColors.red : ZapColors.ice,
                              shape: _recording ? BoxShape.rectangle : BoxShape.circle,
                              borderRadius: _recording ? BorderRadius.circular(12) : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                    _tile(Icons.photo_library_outlined, 'Importer', _import),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_countdown > 0)
          IgnorePointer(
            child: Center(child: Text('$_countdown', style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow))),
          ),
      ],
    );
  }
}
