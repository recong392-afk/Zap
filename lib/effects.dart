import 'package:flutter/material.dart';

/// Un effet de couleur. Il est enregistré avec la vidéo ou la photo (non destructif) et appliqué à l'affichage.
class ZapEffect {
  const ZapEffect(this.id, this.label, {this.vip = false, this.matrix});
  final String id;
  final String label;
  final bool vip;
  final List<double>? matrix;
}

List<double> _saturation(double s) {
  const r = 0.2126;
  const g = 0.7152;
  const b = 0.0722;
  final ir = (1 - s) * r;
  final ig = (1 - s) * g;
  final ib = (1 - s) * b;
  return [
    ir + s, ig, ib, 0, 0,
    ir, ig + s, ib, 0, 0,
    ir, ig, ib + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

/// Gratuits : normal, glace, noir et blanc, néon. VIP : cyber, nuit rouge, éclat.
/// Les identifiants VIP sont aussi listés dans supabase/schema.sql (enforce_vip_effect).
final List<ZapEffect> zapEffects = [
  const ZapEffect('normal', 'Normal'),
  ZapEffect('glace', 'Glace', matrix: [
    0.9, 0, 0, 0, 0,
    0, 1.0, 0, 0, 8,
    0, 0, 1.2, 0, 14,
    0, 0, 0, 1, 0,
  ]),
  ZapEffect('mono', 'Noir et blanc', matrix: _saturation(0)),
  ZapEffect('neon', 'Néon', matrix: _saturation(1.8)),
  ZapEffect('cyber', 'Cyber', vip: true, matrix: [
    1.0, 0, 0, 0, -25,
    0, 1.25, 0, 0, -20,
    0, 0, 1.55, 0, -10,
    0, 0, 0, 1, 0,
  ]),
  ZapEffect('nuit_rouge', 'Nuit rouge', vip: true, matrix: [
    1.3, 0, 0, 0, 12,
    0, 0.65, 0, 0, 0,
    0, 0, 0.8, 0, 6,
    0, 0, 0, 1, 0,
  ]),
  ZapEffect('eclat', 'Éclat', vip: true, matrix: [
    1.12, 0, 0, 0, 20,
    0, 1.12, 0, 0, 20,
    0, 0, 1.12, 0, 22,
    0, 0, 0, 1, 0,
  ]),
];

ZapEffect effectById(String? id) =>
    zapEffects.firstWhere((e) => e.id == id, orElse: () => zapEffects.first);

class EffectLayer extends StatelessWidget {
  const EffectLayer({super.key, required this.effectId, required this.child});
  final String? effectId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final matrix = effectById(effectId).matrix;
    if (matrix == null) return child;
    return ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: child);
  }
}
