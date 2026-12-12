import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

/// Petit badge « VIP » à côté du nom.
class VipBadge extends StatelessWidget {
  const VipBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Compte VIP',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(color: ZapColors.cyan, borderRadius: BorderRadius.circular(8)),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium, size: 12, color: ZapColors.night),
            SizedBox(width: 2),
            Text('VIP', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: ZapColors.night)),
          ],
        ),
      ),
    );
  }
}

/// Une pastille ronde avec l'initiale du nom, et un anneau en option (statuts).
class ZapAvatar extends StatelessWidget {
  const ZapAvatar({super.key, required this.name, this.size = 52, this.ring, this.icon});
  final String name;
  final double size;
  final Color? ring;
  final IconData? icon;

  static const _palette = [
    Color(0xFF7A2F1C),
    Color(0xFF2F4F6B),
    Color(0xFF4B3A6B),
    Color(0xFF2F6B55),
    Color(0xFF6B5A2F),
    Color(0xFF6B2F4F),
  ];

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    final color = _palette[name.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length];
    final inner = CircleAvatar(
      radius: ring == null ? size / 2 : (size - 8) / 2,
      backgroundColor: color,
      child: icon != null
          ? Icon(icon, color: ZapColors.ice, size: size * 0.45)
          : Text(letter, style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: ZapColors.ice)),
    );
    if (ring == null) return inner;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: 2.5)),
      child: inner,
    );
  }
}

/// L'heure d'un message : « 17:02 » aujourd'hui, « Hier », sinon la date.
String timeLabel(String? iso) {
  if (iso == null) return '';
  final t = DateTime.tryParse(iso)?.toLocal();
  if (t == null) return '';
  final now = DateTime.now();
  final day = DateTime(t.year, t.month, t.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  if (diff == 1) return 'Hier';
  return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
}

/// « il y a 5 minutes », « il y a 2 h ».
String agoLabel(String? iso) {
  final t = DateTime.tryParse(iso ?? '')?.toLocal();
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'à l’instant';
  if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
  return 'il y a ${d.inHours} h';
}

/// Vrai si la personne connectée a un compte VIP.
Future<bool> loadIsVip() async {
  final db = Supabase.instance.client;
  final uid = db.auth.currentUser?.id;
  if (uid == null) return false;
  try {
    final row = await db.from('profiles').select('is_vip').eq('id', uid).maybeSingle();
    return row?['is_vip'] == true;
  } catch (_) {
    return false;
  }
}

/// 1 234 → « 1,2 K », 2 500 000 → « 2,5 M ».
String countLabel(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) return '${(n / 1000).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '')} K';
  return '${(n / 1000000).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '')} M';
}

/// Le logo de Zap : un éclair qui pulse doucement.
class ZapLogo extends StatefulWidget {
  const ZapLogo({super.key, this.size = 110, this.showName = true});
  final double size;
  final bool showName;

  @override
  State<ZapLogo> createState() => _ZapLogoState();
}

class _ZapLogoState extends State<ZapLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Transform.scale(
            scale: 0.96 + 0.08 * Curves.easeInOut.transform(_c.value),
            child: SizedBox(
              width: widget.size * 0.62,
              height: widget.size,
              child: CustomPaint(painter: _BoltPainter(_c.value)),
            ),
          ),
        ),
        if (widget.showName) ...[
          const SizedBox(height: 8),
          Text('Zap', style: TextStyle(fontSize: widget.size * 0.34, fontWeight: FontWeight.w800, color: ZapColors.ice, letterSpacing: 1)),
        ],
      ],
    );
  }
}

class _BoltPainter extends CustomPainter {
  _BoltPainter(this.t);
  final double t;
  static const _pts = [Offset(600, 96), Offset(290, 560), Offset(478, 560), Offset(402, 930), Offset(742, 430), Offset(546, 430), Offset(690, 96)];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 834;
    final dx = (size.width - 452 * s) / 2;
    final path = Path();
    for (var i = 0; i < _pts.length; i++) {
      final p = Offset((_pts[i].dx - 290) * s + dx, (_pts[i].dy - 96) * s);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = ZapColors.cyan.withAlpha((90 + 90 * t).toInt())
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 + 12 * t),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD666), Color(0xFFFF7C38), Color(0xFFFF3B5C)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _BoltPainter old) => old.t != t;
}
