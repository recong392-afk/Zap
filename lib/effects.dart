import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Un effet. Il est enregistré avec la publication (non destructif) et appliqué à l'affichage.
/// Les effets « animés » sont des créations de Zap, réservées aux VIP.
class ZapEffect {
  const ZapEffect(this.id, this.label, {this.vip = false, this.matrix, this.fx});
  final String id;
  final String label;
  final bool vip;
  final List<double>? matrix;
  final String? fx; // nom de l'animation superposée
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

/// Gratuits : 14 effets de couleur. VIP : 8 animations créées pour Zap.
/// Les identifiants VIP sont aussi listés dans la base (fonction enforce_vip_effect).
final List<ZapEffect> zapEffects = [
  const ZapEffect('normal', 'Normal'),
  ZapEffect('glace', 'Glace', matrix: [0.9, 0, 0, 0, 0, 0, 1.0, 0, 0, 8, 0, 0, 1.2, 0, 14, 0, 0, 0, 1, 0]),
  ZapEffect('mono', 'Noir et blanc', matrix: _saturation(0)),
  ZapEffect('neon', 'Néon', matrix: _saturation(1.8)),
  ZapEffect('sepia', 'Sépia', matrix: [0.393, 0.769, 0.189, 0, 0, 0.349, 0.686, 0.168, 0, 0, 0.272, 0.534, 0.131, 0, 0, 0, 0, 0, 1, 0]),
  ZapEffect('vintage', 'Vintage', matrix: [0.9, 0.1, 0, 0, 12, 0.1, 0.8, 0.1, 0, 6, 0, 0.1, 0.7, 0, 0, 0, 0, 0, 1, 0]),
  ZapEffect('chaud', 'Chaud', matrix: [1.15, 0, 0, 0, 8, 0, 1.0, 0, 0, 0, 0, 0, 0.85, 0, 0, 0, 0, 0, 1, 0]),
  ZapEffect('contraste', 'Contraste', matrix: [1.3, 0, 0, 0, -38, 0, 1.3, 0, 0, -38, 0, 0, 1.3, 0, -38, 0, 0, 0, 1, 0]),
  ZapEffect('fondu', 'Fondu', matrix: [0.8, 0, 0, 0, 40, 0, 0.8, 0, 0, 40, 0, 0, 0.8, 0, 45, 0, 0, 0, 1, 0]),
  ZapEffect('nuit', 'Nuit bleue', matrix: [0.7, 0, 0, 0, 0, 0, 0.8, 0, 0, 0, 0, 0, 1.2, 0, 15, 0, 0, 0, 1, 0]),
  ZapEffect('dore', 'Doré', matrix: [1.1, 0.05, 0, 0, 10, 0, 1.05, 0, 0, 8, 0, 0, 0.8, 0, 0, 0, 0, 0, 1, 0]),
  ZapEffect('rose', 'Rose poudré', matrix: [1.1, 0, 0.05, 0, 18, 0, 0.95, 0, 0, 0, 0.05, 0, 1.05, 0, 12, 0, 0, 0, 1, 0]),
  ZapEffect('sature', 'Saturé', matrix: _saturation(1.4)),
  ZapEffect('pastel', 'Pastel', matrix: [0.85, 0.1, 0.05, 0, 30, 0.05, 0.85, 0.1, 0, 30, 0.05, 0.1, 0.85, 0, 30, 0, 0, 0, 1, 0]),
  ZapEffect('aurore', 'Aurore', vip: true, fx: 'aurore', matrix: _saturation(1.2)),
  ZapEffect('pluie_neon', 'Pluie néon', vip: true, fx: 'pluie_neon', matrix: [0.8, 0, 0, 0, 0, 0, 0.9, 0, 0, 0, 0, 0, 1.3, 0, 10, 0, 0, 0, 1, 0]),
  ZapEffect('braise', 'Braise', vip: true, fx: 'braise', matrix: [1.2, 0, 0, 0, 6, 0, 0.85, 0, 0, 0, 0, 0, 0.7, 0, 0, 0, 0, 0, 1, 0]),
  ZapEffect('hologramme', 'Hologramme', vip: true, fx: 'hologramme', matrix: [0.8, 0, 0, 0, 0, 0, 1.1, 0, 0, 10, 0, 0, 1.3, 0, 20, 0, 0, 0, 1, 0]),
  ZapEffect('constellation', 'Constellation', vip: true, fx: 'constellation', matrix: [0.75, 0, 0, 0, 0, 0, 0.8, 0, 0, 0, 0, 0, 1.15, 0, 18, 0, 0, 0, 1, 0]),
  ZapEffect('onde', 'Onde de choc', vip: true, fx: 'onde', matrix: _saturation(1.3)),
  ZapEffect('prisme', 'Prisme', vip: true, fx: 'prisme', matrix: [1.1, 0, 0, 0, 8, 0, 1.1, 0, 0, 8, 0, 0, 1.1, 0, 8, 0, 0, 0, 1, 0]),
  ZapEffect('cristal', 'Cristal', vip: true, fx: 'cristal', matrix: [0.95, 0, 0, 0, 14, 0, 1.0, 0, 0, 18, 0, 0, 1.1, 0, 26, 0, 0, 0, 1, 0]),
];

ZapEffect effectById(String? id) => zapEffects.firstWhere((e) => e.id == id, orElse: () => zapEffects.first);

/// Applique l'effet (couleurs, puis animation superposée pour les effets VIP).
class EffectLayer extends StatelessWidget {
  const EffectLayer({super.key, required this.effectId, required this.child});
  final String? effectId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final effect = effectById(effectId);
    final matrix = effect.matrix;
    final fx = effect.fx;
    final colored = matrix == null ? child : ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: child);
    if (fx == null) return colored;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        colored,
        Positioned.fill(child: IgnorePointer(child: _FxLayer(kind: fx))),
      ],
    );
  }
}

class _FxLayer extends StatefulWidget {
  const _FxLayer({required this.kind});
  final String kind;

  @override
  State<_FxLayer> createState() => _FxLayerState();
}

class _FxLayerState extends State<_FxLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(painter: _FxPainter(widget.kind, _c.value), size: Size.infinite),
    );
  }
}

class _FxPainter extends CustomPainter {
  _FxPainter(this.kind, this.t);
  final String kind;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case 'aurore':
        _aurore(canvas, size);
      case 'pluie_neon':
        _pluie(canvas, size);
      case 'braise':
        _braise(canvas, size);
      case 'hologramme':
        _hologramme(canvas, size);
      case 'constellation':
        _constellation(canvas, size);
      case 'onde':
        _onde(canvas, size);
      case 'prisme':
        _prisme(canvas, size);
      case 'cristal':
        _cristal(canvas, size);
    }
  }

  double _wave(double phase) => 0.5 + 0.5 * math.sin(2 * math.pi * (t + phase));

  void _aurore(Canvas canvas, Size s) {
    const colors = [Color(0xFF3DFFB0), Color(0xFF4D7CFF), Color(0xFFB04DFF)];
    for (var i = 0; i < 3; i++) {
      final x = s.width * (0.2 + 0.6 * _wave(i / 3));
      final y = s.height * (0.18 + 0.1 * i + 0.08 * _wave(i / 2));
      final paint = Paint()
        ..color = colors[i].withAlpha(70)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: s.width * 0.9, height: s.height * 0.16), paint);
    }
  }

  void _pluie(Canvas canvas, Size s) {
    final r = math.Random(7);
    for (var i = 0; i < 45; i++) {
      final x = r.nextDouble() * s.width;
      final speed = 0.6 + r.nextDouble() * 1.2;
      final len = 18 + r.nextDouble() * 40;
      final y = ((r.nextDouble() + t * speed) % 1.15 - 0.075) * s.height;
      final paint = Paint()
        ..color = (i.isEven ? const Color(0xFF3DE8FF) : const Color(0xFFFF3DCB)).withAlpha(150)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, y), Offset(x, y + len), paint);
    }
  }

  void _braise(Canvas canvas, Size s) {
    final r = math.Random(11);
    for (var i = 0; i < 36; i++) {
      final baseX = r.nextDouble() * s.width;
      final speed = 0.3 + r.nextDouble() * 0.7;
      final p = (r.nextDouble() + t * speed) % 1.0;
      final x = baseX + math.sin((p + i) * 6) * 14;
      final y = s.height * (1.05 - p * 1.1);
      final radius = 1.5 + r.nextDouble() * 3;
      final alpha = (255 * (1 - p)).clamp(0, 255).toInt();
      canvas.drawCircle(
        Offset(x, y),
        radius * 2.4,
        Paint()
          ..color = const Color(0xFFFF7A2F).withAlpha(alpha ~/ 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = const Color(0xFFFFC27A).withAlpha(alpha));
    }
  }

  void _hologramme(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF3DE8FF).withAlpha(22));
    final line = Paint()..color = Colors.white.withAlpha(20);
    for (double y = 0; y < s.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, s.width, 1.5), line);
    }
    final bandY = s.height * ((t * 1.3) % 1.0);
    canvas.drawRect(Rect.fromLTWH(0, bandY, s.width, 36), Paint()..color = const Color(0xFF8BF3FF).withAlpha(40));
    if (_wave(0.0) > 0.93) {
      canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white.withAlpha(25));
    }
  }

  void _constellation(Canvas canvas, Size s) {
    final r = math.Random(21);
    final pts = [for (var i = 0; i < 38; i++) Offset(r.nextDouble() * s.width, r.nextDouble() * s.height)];
    final link = Paint()
      ..color = Colors.white.withAlpha(45)
      ..strokeWidth = 1;
    for (var i = 0; i < pts.length; i++) {
      for (var j = i + 1; j < pts.length; j++) {
        if ((pts[i] - pts[j]).distance < s.width * 0.22) canvas.drawLine(pts[i], pts[j], link);
      }
    }
    for (var i = 0; i < pts.length; i++) {
      final twinkle = 0.35 + 0.65 * _wave(i / pts.length);
      canvas.drawCircle(pts[i], 1.6 + 1.6 * twinkle, Paint()..color = Colors.white.withAlpha((255 * twinkle).toInt()));
    }
  }

  void _onde(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final maxR = s.shortestSide * 0.75;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      canvas.drawCircle(
        c,
        maxR * p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 + 5 * (1 - p)
          ..color = const Color(0xFFFF6A3D).withAlpha((200 * (1 - p)).toInt()),
      );
    }
  }

  void _prisme(Canvas canvas, Size s) {
    final shift = (t * 2.4) % 2.4 - 0.7;
    final shader = LinearGradient(
      begin: Alignment(-1 + shift, -1),
      end: Alignment(-0.2 + shift, 1),
      colors: const [
        Color(0x00FFFFFF),
        Color(0x66FF3D6A),
        Color(0x66FFD23D),
        Color(0x663DFFB0),
        Color(0x663DB0FF),
        Color(0x66B03DFF),
        Color(0x00FFFFFF),
      ],
    ).createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..shader = shader..blendMode = BlendMode.screen);
  }

  void _cristal(Canvas canvas, Size s) {
    final frost = RadialGradient(
      colors: [Colors.transparent, const Color(0x55BFEFFF)],
      stops: const [0.55, 1.0],
    ).createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..shader = frost);
    final r = math.Random(5);
    for (var i = 0; i < 16; i++) {
      final c = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final k = _wave(i / 16);
      final len = 4 + 10 * k;
      final p = Paint()
        ..color = Colors.white.withAlpha((230 * k).toInt())
        ..strokeWidth = 1.4;
      canvas.drawLine(c - Offset(len, 0), c + Offset(len, 0), p);
      canvas.drawLine(c - Offset(0, len), c + Offset(0, len), p);
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) => old.t != t || old.kind != kind;
}

/// La bande d'effets : 14 gratuits, puis les effets VIP animés (avec un cadenas pour les autres).
class EffectStrip extends StatelessWidget {
  const EffectStrip({super.key, required this.selected, required this.isVip, required this.onPick, required this.onLocked});
  final String selected;
  final bool isVip;
  final void Function(ZapEffect effect) onPick;
  final void Function(ZapEffect effect) onLocked;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final e in zapEffects)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.label),
                avatar: e.vip ? Icon(isVip ? Icons.workspace_premium : Icons.lock_outline, size: 14) : null,
                selected: selected == e.id,
                onSelected: (_) => (e.vip && !isVip) ? onLocked(e) : onPick(e),
              ),
            ),
        ],
      ),
    );
  }
}
