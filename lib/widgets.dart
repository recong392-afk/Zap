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
