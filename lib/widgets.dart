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
