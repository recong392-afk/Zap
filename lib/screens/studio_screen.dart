import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../edit_engine.dart';
import '../effects.dart';
import '../sounds.dart';
import '../theme.dart';
import '../widgets.dart';

/// Le résultat du montage : l'effet et la liste des réglages (morceaux, textes, musique).
class StudioResult {
  const StudioResult({required this.effect, required this.data, this.asStatus = false});
  final String effect;
  final EditData data;
  final bool asStatus; // « Mon statut » : publier comme statut de 24 heures
}

/// Zap Studio : un montage avec une frise chronologique. Diviser, supprimer, vitesse, ajuster, textes,
/// musique, volume et effets. Le montage est enregistré avec la vidéo et appliqué à la lecture.
class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.path, this.isPhoto = false, this.effect = 'normal', this.initial, this.speed, this.musicKey});
  final String path;
  final bool isPhoto;
  final String effect;
  final StudioResult? initial;
  final double? speed;
  final String? musicKey;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  VideoPlayerController? _player;
  EditPlayer? _ep;
  MusicPlayer? _music;
  late EditData _data;
  late String _effect = widget.effect;
  final _text = TextEditingController();
  int _selected = 0;
  int _sourceMs = 1;
  bool _ready = false;
  bool _isVip = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _data = initial != null ? (EditData.fromJson(initial.data.toJson()) ?? EditData()) : EditData(musicKey: widget.musicKey);
    loadIsVip().then((v) {
      if (mounted) setState(() => _isVip = v);
    });
    if (widget.isPhoto) {
      _ready = true;
      _applyMusic();
      return;
    }
    final player = VideoPlayerController.file(File(widget.path));
    _player = player;
    player.initialize().then((_) async {
      _sourceMs = player.value.duration.inMilliseconds <= 0 ? 1 : player.value.duration.inMilliseconds;
      if (_data.segments.isEmpty) {
        _data.segments = [Segment(0, _sourceMs, widget.speed ?? 1.0)];
      }
      for (final s in _data.segments) {
        s.endMs = s.endMs.clamp(1, _sourceMs);
        s.startMs = s.startMs.clamp(0, s.endMs - 1);
      }
      await player.setLooping(false);
      final ep = EditPlayer(player, _data);
      _ep = ep;
      await ep.start();
      await _applyMusic();
      if (mounted) setState(() => _ready = true);
    }).catchError((_) {
      if (mounted) setState(() => _error = 'Impossible d’ouvrir cette vidéo');
    });
  }

  Future<void> _applyMusic() async {
    await _music?.dispose();
    _music = null;
    final sound = soundByKey(_data.musicKey);
    await _player?.setVolume(_data.origVol);
    if (sound == null) return;
    final m = MusicPlayer();
    _music = m;
    await m.load(sound, _data.musicVol);
    await m.play();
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

  String _fmt(int ms) {
    final s = (ms / 1000).floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _finish(bool asStatus) {
    Navigator.of(context).pop(StudioResult(effect: _effect, data: _data, asStatus: asStatus));
  }

  void _sheet(Widget Function(StateSetter setSheet) build) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ZapColors.card,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(child: StatefulBuilder(builder: (context, setSheet) => build(setSheet))),
      ),
    );
  }

  void _selectAt(int ms) {
    var acc = 0;
    for (var i = 0; i < _data.segments.length; i++) {
      acc += _data.segments[i].outMs;
      if (ms < acc) {
        setState(() => _selected = i);
        return;
      }
    }
    setState(() => _selected = _data.segments.length - 1);
  }

  // --- Outils ---

  Future<void> _split() async {
    final ep = _ep;
    if (ep == null) return;
    final i = ep.index.clamp(0, _data.segments.length - 1);
    final s = _data.segments[i];
    final at = ep.sourceMs;
    if (at <= s.startMs + 300 || at >= s.endMs - 300) {
      _toast('Place la tête de lecture au milieu d’un morceau');
      return;
    }
    final tail = Segment(at, s.endMs, s.speed);
    s.endMs = at;
    _data.segments.insert(i + 1, tail);
    setState(() => _selected = i);
  }

  Future<void> _delete() async {
    final ep = _ep;
    if (ep == null) return;
    if (_data.segments.length <= 1) {
      _toast('Il faut garder au moins un morceau');
      return;
    }
    _data.segments.removeAt(_selected.clamp(0, _data.segments.length - 1));
    _selected = _selected.clamp(0, _data.segments.length - 1);
    await ep.reload(from: _selected);
    if (mounted) setState(() {});
  }

  void _speedTool() {
    final ep = _ep;
    if (ep == null) return;
    _sheet((setSheet) {
      final s = _data.segments[_selected.clamp(0, _data.segments.length - 1)];
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Vitesse du morceau sélectionné', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final v in const [0.25, 0.5, 1.0, 1.5, 2.0, 3.0])
                  ChoiceChip(
                    label: Text('${v}x'),
                    selected: s.speed == v,
                    onSelected: (_) async {
                      s.speed = v;
                      await ep.reload(from: _selected);
                      setSheet(() {});
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }

  void _trimTool() {
    final ep = _ep;
    if (ep == null) return;
    _sheet((setSheet) {
      final s = _data.segments[_selected.clamp(0, _data.segments.length - 1)];
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ajuster le morceau sélectionné', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            RangeSlider(
              values: RangeValues(s.startMs.toDouble(), s.endMs.toDouble()),
              min: 0,
              max: _sourceMs.toDouble(),
              labels: RangeLabels(_fmt(s.startMs), _fmt(s.endMs)),
              onChanged: (v) {
                if (v.end - v.start < 400) return;
                s.startMs = v.start.toInt();
                s.endMs = v.end.toInt();
                setSheet(() {});
                setState(() {});
              },
              onChangeEnd: (_) => ep.reload(from: _selected),
            ),
            Text('${_fmt(s.startMs)} → ${_fmt(s.endMs)}  (vidéo d’origine : ${_fmt(_sourceMs)})', style: const TextStyle(color: ZapColors.muted, fontSize: 12)),
          ],
        ),
      );
    });
  }

  void _textTool() {
    final ep = _ep;
    _sheet((setSheet) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Texte', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 10),
              TextField(controller: _text, maxLength: 60, decoration: const InputDecoration(hintText: 'Écris ton texte')),
              FilledButton.icon(
                onPressed: () {
                  final t = _text.text.trim();
                  if (t.isEmpty) return;
                  final start = ep?.outputMs.value ?? 0;
                  final end = widget.isPhoto ? 24 * 3600 * 1000 : start + 3000;
                  _data.texts.add(TextItem(t, widget.isPhoto ? 0 : start, end));
                  _text.clear();
                  setSheet(() {});
                  setState(() {});
                },
                icon: const Icon(Icons.add),
                label: Text(widget.isPhoto ? 'Ajouter le texte' : 'Ajouter ici pendant 3 secondes'),
              ),
              for (var i = 0; i < _data.texts.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_data.texts[i].text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: widget.isPhoto ? null : Text('${_fmt(_data.texts[i].startMs)} → ${_fmt(_data.texts[i].endMs)}', style: const TextStyle(color: ZapColors.muted)),
                  trailing: IconButton(
                    tooltip: 'Supprimer',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      _data.texts.removeAt(i);
                      setSheet(() {});
                      setState(() {});
                    },
                  ),
                ),
            ],
          ),
        ));
  }

  Future<void> _musicTool() async {
    final choice = await showSoundsSheet(context, selected: _data.musicKey);
    if (choice == null || !mounted) return;
    _data.musicKey = choice.isEmpty ? null : choice;
    await _applyMusic();
    if (mounted) setState(() {});
  }

  void _volumeTool() {
    _sheet((setSheet) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Volume', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (!widget.isPhoto) ...[
                const SizedBox(height: 8),
                const Text('Son de la vidéo'),
                Slider(
                  value: _data.origVol,
                  onChanged: (v) {
                    _data.origVol = v;
                    _player?.setVolume(v);
                    setSheet(() {});
                  },
                ),
              ],
              const Text('Musique'),
              Slider(
                value: _data.musicVol,
                onChanged: _data.musicKey == null
                    ? null
                    : (v) {
                        _data.musicVol = v;
                        _music?.setVolume(v);
                        setSheet(() {});
                      },
              ),
              if (_data.musicKey == null) const Text('Choisis d’abord une musique.', style: TextStyle(color: ZapColors.muted, fontSize: 12)),
            ],
          ),
        ));
  }

  void _effectsTool() {
    _sheet((setSheet) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('Effets : 14 gratuits, puis les animations VIP', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              const SizedBox(height: 12),
              EffectStrip(
                selected: _effect,
                isVip: _isVip,
                onPick: (e) {
                  setState(() => _effect = e.id);
                  setSheet(() {});
                },
                onLocked: _locked,
              ),
            ],
          ),
        ));
  }

  @override
  void dispose() {
    _ep?.dispose();
    _player?.dispose();
    _music?.dispose();
    _text.dispose();
    super.dispose();
  }

  // --- Affichage ---

  Widget _tool(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: SizedBox(
            width: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 26, color: ZapColors.ice),
                const SizedBox(height: 3),
                Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: ZapColors.silver)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeline() {
    final ep = _ep;
    if (ep == null) return const SizedBox.shrink();
    final total = _data.totalMs < 1 ? 1 : _data.totalMs;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          final ms = (d.localPosition.dx / w * total).round().clamp(0, total);
          ep.seekOutput(ms);
          _selectAt(ms);
        },
        child: SizedBox(
          height: 112,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 48,
                child: Row(
                  children: [
                    for (var i = 0; i < _data.segments.length; i++)
                      Expanded(
                        flex: _data.segments[i].outMs.clamp(1, 1 << 30),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: ZapColors.blue,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: i == _selected ? ZapColors.cyan : Colors.transparent, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${(_data.segments[i].outMs / 1000).toStringAsFixed(1)} s${_data.segments[i].speed != 1 ? ' · ${_data.segments[i].speed}x' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: const TextStyle(fontSize: 11, color: ZapColors.ice),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final t in _data.texts)
                Positioned(
                  top: 54,
                  left: (w * t.startMs / total).clamp(0, w - 8),
                  width: (w * (t.endMs.clamp(0, total) - t.startMs) / total).clamp(8, w),
                  height: 22,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(color: ZapColors.pill, borderRadius: BorderRadius.circular(6)),
                    alignment: Alignment.centerLeft,
                    child: Text('Aa ${t.text}', maxLines: 1, overflow: TextOverflow.clip, style: const TextStyle(fontSize: 11, color: ZapColors.cyan)),
                  ),
                ),
              if (_data.musicKey != null)
                Positioned(
                  top: 82,
                  left: 0,
                  right: 0,
                  height: 22,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(color: ZapColors.card, borderRadius: BorderRadius.circular(6), border: Border.all(color: ZapColors.line)),
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        const Icon(Icons.music_note, size: 14, color: ZapColors.cyan),
                        const SizedBox(width: 4),
                        Text(soundByKey(_data.musicKey)?.title ?? 'Musique', style: const TextStyle(fontSize: 11, color: ZapColors.silver)),
                      ],
                    ),
                  ),
                ),
              ValueListenableBuilder<int>(
                valueListenable: ep.outputMs,
                builder: (context, ms, _) => Positioned(
                  left: (w * ms / total).clamp(0, w - 2),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: ZapColors.ice),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(_error!)));
    }
    final player = _player;
    final ep = _ep;
    Widget media = const Center(child: CircularProgressIndicator());
    if (widget.isPhoto) {
      media = EffectLayer(effectId: _effect, child: Image.file(File(widget.path), fit: BoxFit.contain, width: double.infinity, height: double.infinity));
    } else if (_ready && player != null) {
      media = EffectLayer(effectId: _effect, child: Center(child: AspectRatio(aspectRatio: player.value.aspectRatio, child: VideoPlayer(player))));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  IconButton(tooltip: 'Retour', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back, color: ZapColors.ice)),
                  const Expanded(child: Center(child: Text('Zap Studio', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)))),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (player == null) return;
                  if (player.value.isPlaying) {
                    player.pause();
                    _music?.pause();
                  } else {
                    player.play();
                    _music?.play();
                  }
                  setState(() {});
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    media,
                    IgnorePointer(
                      child: ep == null
                          ? Center(child: _TextOverlay(items: _data.texts.map((t) => t.text).toList()))
                          : ValueListenableBuilder<int>(
                              valueListenable: ep.outputMs,
                              builder: (context, ms, _) => Center(
                                child: _TextOverlay(items: [for (final t in _data.texts) if (ms >= t.startMs && ms < t.endMs) t.text]),
                              ),
                            ),
                    ),
                    if (player != null && _ready && !player.value.isPlaying)
                      const Center(child: Icon(Icons.play_circle_fill, size: 64, color: Colors.white54)),
                  ],
                ),
              ),
            ),
            if (ep != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: ValueListenableBuilder<int>(
                  valueListenable: ep.outputMs,
                  builder: (context, ms, _) => Text('${_fmt(ms)} / ${_fmt(_data.totalMs)}', style: const TextStyle(color: ZapColors.muted, fontSize: 12)),
                ),
              ),
            if (_ready && ep != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _timeline()),
            SizedBox(
              height: 70,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                children: [
                  if (!widget.isPhoto) _tool(Icons.call_split, 'Diviser', _split),
                  if (!widget.isPhoto) _tool(Icons.delete_outline, 'Supprimer', _delete),
                  if (!widget.isPhoto) _tool(Icons.speed, 'Vitesse', _speedTool),
                  if (!widget.isPhoto) _tool(Icons.content_cut, 'Ajuster', _trimTool),
                  _tool(Icons.text_fields, 'Texte', _textTool),
                  _tool(Icons.music_note, 'Musique', _musicTool),
                  _tool(Icons.volume_up_outlined, 'Volume', _volumeTool),
                  _tool(Icons.auto_awesome, 'Effets', _effectsTool),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _ready ? () => _finish(true) : null,
                      child: Container(
                        height: 50,
                        decoration: BoxDecoration(color: ZapColors.ice, borderRadius: BorderRadius.circular(8)),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ZapAvatar(name: 'Moi', size: 26),
                            SizedBox(width: 8),
                            Text('Mon statut', style: TextStyle(color: ZapColors.night, fontWeight: FontWeight.w700, fontSize: 15)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: _ready ? () => _finish(false) : null,
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: ZapColors.cyan, borderRadius: BorderRadius.circular(8)),
                        child: const Text('Suivant', style: TextStyle(color: ZapColors.night, fontWeight: FontWeight.w800, fontSize: 16)),
                      ),
                    ),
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

class _TextOverlay extends StatelessWidget {
  const _TextOverlay({required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final t in items)
            Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ZapColors.ice, shadows: zapTextShadow)),
        ],
      ),
    );
  }
}
