import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// Un morceau de la vidéo source : de `startMs` à `endMs`, à la vitesse `speed`.
class Segment {
  Segment(this.startMs, this.endMs, [this.speed = 1.0]);
  int startMs;
  int endMs;
  double speed;

  int get outMs => ((endMs - startMs) / speed).round();

  Map<String, dynamic> toJson() => {'s': startMs, 'e': endMs, 'sp': speed};
  static Segment fromJson(Map<String, dynamic> j) =>
      Segment((j['s'] as num).toInt(), (j['e'] as num).toInt(), (j['sp'] as num?)?.toDouble() ?? 1.0);
}

/// Un texte affiché entre `startMs` et `endMs` de la vidéo montée.
class TextItem {
  TextItem(this.text, this.startMs, this.endMs);
  String text;
  int startMs;
  int endMs;

  Map<String, dynamic> toJson() => {'t': text, 'a': startMs, 'b': endMs};
  static TextItem fromJson(Map<String, dynamic> j) => TextItem(j['t'] as String, (j['a'] as num).toInt(), (j['b'] as num).toInt());
}

/// Le montage complet, enregistré avec la publication et appliqué à la lecture (non destructif).
class EditData {
  EditData({List<Segment>? segments, List<TextItem>? texts, this.musicKey, this.musicVol = 0.8, this.origVol = 1.0})
      : segments = segments ?? [],
        texts = texts ?? [];
  List<Segment> segments;
  List<TextItem> texts;
  String? musicKey; // « zap:neon_nights »
  double musicVol;
  double origVol;

  int get totalMs => segments.fold<int>(0, (sum, s) => sum + s.outMs);

  Map<String, dynamic> toJson() => {
        'v': 1,
        'segments': [for (final s in segments) s.toJson()],
        'texts': [for (final t in texts) t.toJson()],
        if (musicKey != null) 'music': {'id': musicKey, 'vol': musicVol},
        'orig': origVol,
      };

  static EditData? fromJson(dynamic j) {
    if (j is! Map) return null;
    try {
      final map = Map<String, dynamic>.from(j);
      final music = map['music'] as Map?;
      return EditData(
        segments: [for (final s in (map['segments'] as List? ?? [])) Segment.fromJson(Map<String, dynamic>.from(s as Map))],
        texts: [for (final t in (map['texts'] as List? ?? [])) TextItem.fromJson(Map<String, dynamic>.from(t as Map))],
        musicKey: music?['id'] as String?,
        musicVol: (music?['vol'] as num?)?.toDouble() ?? 0.8,
        origVol: (map['orig'] as num?)?.toDouble() ?? 1.0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Anciennes publications : coupe, vitesse et texte simples.
  static EditData fromLegacy(Map<String, dynamic> v) {
    final start = (v['trim_start_ms'] as num?)?.toInt() ?? 0;
    final end = (v['trim_end_ms'] as num?)?.toInt();
    final speed = (v['speed'] as num?)?.toDouble() ?? 1.0;
    final text = v['overlay_text'] as String?;
    return EditData(
      segments: end == null && start == 0 && speed == 1.0 ? [] : [Segment(start, end ?? 24 * 3600 * 1000, speed)],
      texts: text == null || text.isEmpty ? [] : [TextItem(text, 0, 24 * 3600 * 1000)],
    );
  }
}

/// Lit une vidéo en suivant les morceaux du montage, l'un après l'autre, en boucle.
class EditPlayer {
  EditPlayer(this.controller, this.data);
  final VideoPlayerController controller;
  EditData data;
  final ValueNotifier<int> outputMs = ValueNotifier<int>(0);
  int index = 0;
  bool _busy = false;

  bool get _hasSegments => data.segments.isNotEmpty;

  Future<void> start({bool play = true}) async {
    await controller.setVolume(data.musicKey != null ? data.origVol.clamp(0.0, 1.0) : data.origVol.clamp(0.0, 1.0));
    controller.addListener(_tick);
    await _enter(0);
    if (play) await controller.play();
  }

  /// Après un changement du montage : on repart du morceau `from`.
  Future<void> reload({int from = 0}) async {
    await _enter(from.clamp(0, _hasSegments ? data.segments.length - 1 : 0));
  }

  Future<void> _enter(int i) async {
    if (!_hasSegments) {
      index = 0;
      await controller.setPlaybackSpeed(1);
      await controller.seekTo(Duration.zero);
      return;
    }
    _busy = true;
    index = i;
    final s = data.segments[i];
    await controller.setPlaybackSpeed(s.speed);
    await controller.seekTo(Duration(milliseconds: s.startMs));
    _busy = false;
  }

  void _tick() {
    final v = controller.value;
    if (!v.isInitialized || _busy) return;
    final pos = v.position.inMilliseconds;
    if (!_hasSegments) {
      outputMs.value = pos;
      if (!v.isPlaying && pos >= v.duration.inMilliseconds - 50 && v.duration.inMilliseconds > 0) {
        controller.seekTo(Duration.zero);
        controller.play();
      }
      return;
    }
    final s = data.segments[index.clamp(0, data.segments.length - 1)];
    final ended = !v.isPlaying && pos >= v.duration.inMilliseconds - 50 && v.duration.inMilliseconds > 0;
    if (pos >= s.endMs || ended) {
      _enter((index + 1) % data.segments.length).then((_) => controller.play());
      return;
    }
    var before = 0;
    for (var k = 0; k < index && k < data.segments.length; k++) {
      before += data.segments[k].outMs;
    }
    outputMs.value = before + ((pos - s.startMs) / s.speed).round().clamp(0, s.outMs);
  }

  /// Aller à un instant de la vidéo montée.
  Future<void> seekOutput(int ms) async {
    if (!_hasSegments) {
      await controller.seekTo(Duration(milliseconds: ms));
      return;
    }
    var acc = 0;
    for (var i = 0; i < data.segments.length; i++) {
      final s = data.segments[i];
      if (ms < acc + s.outMs || i == data.segments.length - 1) {
        await _enter(i);
        final within = ((ms - acc) * s.speed).round().clamp(0, s.endMs - s.startMs);
        await controller.seekTo(Duration(milliseconds: s.startMs + within));
        outputMs.value = ms;
        return;
      }
      acc += s.outMs;
    }
  }

  /// La position actuelle dans la vidéo source (pour diviser un morceau).
  int get sourceMs => controller.value.position.inMilliseconds;

  void dispose() {
    controller.removeListener(_tick);
    outputMs.dispose();
  }
}
