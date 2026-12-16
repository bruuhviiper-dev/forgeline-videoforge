import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum EntitlementSource { subscription, lifetime }

@immutable
class Entitlement {
  final bool isPro;
  final EntitlementSource? source;
  final bool inGrace;

  const Entitlement.free() : isPro = false, source = null, inGrace = false;
  const Entitlement.pro({required EntitlementSource this.source, this.inGrace = false}) : isPro = true;

  static const _keyIsPro    = 'entitlement_is_pro';
  static const _keySource   = 'entitlement_source';
  static const _keyVerified = 'entitlement_last_verified';
  static const _graceDays   = 7;

  static Future<Entitlement> fromCache() async {
    final prefs = await SharedPreferences.getInstance();
    final isPro = prefs.getBool(_keyIsPro) ?? false;
    if (!isPro) return const Entitlement.free();

    final lastVerified = prefs.getInt(_keyVerified) ?? 0;
    final daysSince = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(lastVerified),
    ).inDays;
    if (daysSince > _graceDays) return const Entitlement.free();

    final sourceStr = prefs.getString(_keySource);
    final src = sourceStr == 'lifetime'
        ? EntitlementSource.lifetime
        : EntitlementSource.subscription;
    return Entitlement.pro(source: src);
  }

  Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsPro, isPro);
    if (isPro) {
      await prefs.setString(_keySource,
          source == EntitlementSource.lifetime ? 'lifetime' : 'subscription');
      await prefs.setInt(_keyVerified, DateTime.now().millisecondsSinceEpoch);
    }
  }
}
