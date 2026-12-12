import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

/// Un son de la bibliothèque Zap : une boucle instrumentale originale, créée pour l'app (sans droits d'auteur).
class ZapSound {
  const ZapSound(this.id, this.title, this.mood);
  final String id;
  final String title;
  final String mood;
  String get asset => 'sounds/$id.wav';
  String get key => 'zap:$id';
}

const zapSounds = [
  ZapSound('neon_nights', 'Neon Nights', 'Synthwave · 104 BPM'),
  ZapSound('braise', 'Braise', 'Sombre et chaud · 92 BPM'),
  ZapSound('aurore', 'Aurore', 'Doux et ouvert · 84 BPM'),
  ZapSound('pulse', 'Pulse', 'Énergique · 124 BPM'),
  ZapSound('chill_dawn', 'Chill Dawn', 'Calme · 76 BPM'),
  ZapSound('street_beat', 'Street Beat', 'Hip-hop · 96 BPM'),
  ZapSound('cosmic', 'Cosmic', 'Spatial · 110 BPM'),
  ZapSound('retro_funk', 'Retro Funk', 'Funk · 108 BPM'),
];

ZapSound? soundByKey(String? key) {
  if (key == null) return null;
  for (final s in zapSounds) {
    if (s.key == key) return s;
  }
  return null;
}

/// Joue un son en boucle (musique d'une vidéo, d'un statut ou de l'éditeur).
class MusicPlayer {
  final AudioPlayer _p = AudioPlayer();
  bool _loaded = false;

  Future<void> load(ZapSound s, double volume) async {
    try {
      await _p.setReleaseMode(ReleaseMode.loop);
      await _p.setVolume(volume.clamp(0.0, 1.0));
      await _p.setSource(AssetSource(s.asset));
      _loaded = true;
    } catch (_) {
      _loaded = false;
    }
  }

  Future<void> play() async {
    if (!_loaded) return;
    try {
      await _p.resume();
    } catch (_) {
      // Le son ne bloque jamais la vidéo.
    }
  }

  Future<void> pause() async {
    try {
      await _p.pause();
    } catch (_) {}
  }

  Future<void> setVolume(double v) async {
    try {
      await _p.setVolume(v.clamp(0.0, 1.0));
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _p.dispose();
    } catch (_) {}
  }
}

/// La feuille « Sons » : écouter un son, le choisir, ou retirer la musique.
/// Renvoie la clé du son (« zap:pulse »), une chaîne vide pour « aucun », ou null si on ferme.
Future<String?> showSoundsSheet(BuildContext context, {String? selected}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ZapColors.card,
    builder: (ctx) => _SoundsSheet(selected: selected),
  );
}

class _SoundsSheet extends StatefulWidget {
  const _SoundsSheet({this.selected});
  final String? selected;

  @override
  State<_SoundsSheet> createState() => _SoundsSheetState();
}

class _SoundsSheetState extends State<_SoundsSheet> {
  final _preview = MusicPlayer();
  String? _playing;

  Future<void> _toggle(ZapSound s) async {
    if (_playing == s.key) {
      await _preview.pause();
      setState(() => _playing = null);
      return;
    }
    await _preview.load(s, 0.9);
    await _preview.play();
    if (mounted) setState(() => _playing = s.key);
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Align(alignment: Alignment.centerLeft, child: Text('Sons', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Musiques originales créées pour Zap, libres de droits.', style: TextStyle(color: ZapColors.muted, fontSize: 12)),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.music_off_outlined),
                    title: const Text('Aucune musique'),
                    trailing: widget.selected == null ? const Icon(Icons.check, color: ZapColors.cyan) : null,
                    onTap: () => Navigator.of(context).pop(''),
                  ),
                  for (final s in zapSounds)
                    ListTile(
                      leading: IconButton.filled(
                        tooltip: _playing == s.key ? 'Pause' : 'Écouter',
                        style: IconButton.styleFrom(backgroundColor: ZapColors.pill, foregroundColor: ZapColors.cyan),
                        onPressed: () => _toggle(s),
                        icon: Icon(_playing == s.key ? Icons.pause : Icons.play_arrow),
                      ),
                      title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(s.mood, style: const TextStyle(color: ZapColors.muted)),
                      trailing: widget.selected == s.key
                          ? const Icon(Icons.check, color: ZapColors.cyan)
                          : TextButton(onPressed: () => Navigator.of(context).pop(s.key), child: const Text('Utiliser')),
                      onTap: () => Navigator.of(context).pop(s.key),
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
