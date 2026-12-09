import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../effects.dart';
import '../theme.dart';
import '../widgets.dart';

/// Les réglages faits dans Zap Studio. Ils sont enregistrés avec la vidéo et appliqués à la lecture.
class StudioResult {
  const StudioResult({required this.effect, required this.startMs, this.endMs, this.speed = 1, this.text = ''});
  final String effect;
  final int startMs;
  final int? endMs;
  final double speed;
  final String text;
}

/// Zap Studio : couper, vitesse, texte et effets (14 gratuits, 8 VIP animés).
class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.path, this.effect = 'normal', this.initial});
  final String path;
  final String effect;
  final StudioResult? initial;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  late final VideoPlayerController _player = VideoPlayerController.file(File(widget.path));
  late String _effect = widget.effect;
  late double _speed = widget.initial?.speed ?? 1;
  late final TextEditingController _text = TextEditingController(text: widget.initial?.text ?? '');
  RangeValues _range = const RangeValues(0, 1);
  double _durationMs = 1;
  bool _ready = false;
  bool _isVip = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    loadIsVip().then((v) {
      if (mounted) setState(() => _isVip = v);
    });
    _player.initialize().then((_) async {
      final d = _player.value.duration.inMilliseconds.toDouble();
      final start = (widget.initial?.startMs ?? 0).toDouble();
      final end = (widget.initial?.endMs ?? d.toInt()).toDouble();
      await _player.setLooping(false);
      await _player.setPlaybackSpeed(_speed);
      await _player.seekTo(Duration(milliseconds: start.toInt()));
      _player.addListener(_loop);
      await _player.play();
      if (!mounted) return;
      setState(() {
        _durationMs = d <= 0 ? 1 : d;
        _range = RangeValues(start.clamp(0, _durationMs), end.clamp(0, _durationMs));
        _ready = true;
      });
    }).catchError((_) {
      if (mounted) setState(() => _error = 'Impossible d’ouvrir cette vidéo');
    });
  }

  void _loop() {
    final v = _player.value;
    if (!v.isInitialized || !v.isPlaying) return;
    if (v.position.inMilliseconds >= _range.end) {
      _player.seekTo(Duration(milliseconds: _range.start.toInt()));
    }
  }

  void _locked(ZapEffect e) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Effet réservé aux VIP'),
        content: Text('Passe en VIP pour utiliser « ${e.label} », une animation créée pour Zap.'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
  }

  String _fmt(double ms) {
    final s = (ms / 1000).floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _done() {
    final fullEnd = _range.end >= _durationMs - 50;
    Navigator.of(context).pop(StudioResult(
      effect: _effect,
      startMs: _range.start.toInt(),
      endMs: fullEnd ? null : _range.end.toInt(),
      speed: _speed,
      text: _text.text.trim(),
    ));
  }

  @override
  void dispose() {
    _player.removeListener(_loop);
    _player.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(_error!)));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zap Studio'),
        actions: [TextButton(onPressed: _ready ? _done : null, child: const Text('Terminer'))],
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  flex: 5,
                  child: GestureDetector(
                    onTap: () => _player.value.isPlaying ? _player.pause() : _player.play(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        EffectLayer(
                          effectId: _effect,
                          child: Center(child: AspectRatio(aspectRatio: _player.value.aspectRatio, child: VideoPlayer(_player))),
                        ),
                        if (_text.text.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(_text.text.trim(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow)),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Couper', style: TextStyle(fontWeight: FontWeight.w700))),
                      RangeSlider(
                        values: _range,
                        min: 0,
                        max: _durationMs,
                        labels: RangeLabels(_fmt(_range.start), _fmt(_range.end)),
                        onChanged: (v) {
                          if (v.end - v.start < 500) return;
                          setState(() => _range = v);
                          _player.seekTo(Duration(milliseconds: v.start.toInt()));
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('${_fmt(_range.start)} → ${_fmt(_range.end)}', style: const TextStyle(color: ZapColors.muted, fontSize: 12)),
                      ),
                      const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text('Vitesse', style: TextStyle(fontWeight: FontWeight.w700))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final s in const [0.5, 1.0, 1.5, 2.0])
                              ChoiceChip(
                                label: Text('${s}x'),
                                selected: _speed == s,
                                onSelected: (_) {
                                  setState(() => _speed = s);
                                  _player.setPlaybackSpeed(s);
                                },
                              ),
                          ],
                        ),
                      ),
                      const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text('Texte', style: TextStyle(fontWeight: FontWeight.w700))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextField(
                          controller: _text,
                          maxLength: 60,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(hintText: 'Ajoute un texte sur la vidéo'),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Text('Effets : 14 gratuits, puis les animations VIP', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      EffectStrip(selected: _effect, isVip: _isVip, onPick: (e) => setState(() => _effect = e.id), onLocked: _locked),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
