import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'web_bridge.dart';

bool get _supported => (web.window as JSObject).has('Notification');

NotifyPermission _parse(String v) => switch (v) {
  'granted' => NotifyPermission.granted,
  'denied' => NotifyPermission.denied,
  _ => NotifyPermission.prompt,
};

NotifyPermission notificationPermission() {
  if (!_supported) return NotifyPermission.unsupported;
  try {
    return _parse(web.Notification.permission);
  } catch (_) {
    return NotifyPermission.unsupported;
  }
}

Future<NotifyPermission> requestNotificationPermission() async {
  if (!_supported) return NotifyPermission.unsupported;
  try {
    final r = await web.Notification.requestPermission().toDart;
    return _parse(r.toDart);
  } catch (_) {
    // Refus, navigateur sans support, iOS hors PWA installée... : silencieux.
    return NotifyPermission.denied;
  }
}

Future<bool> showSystemNotification(String title, String body) async {
  if (notificationPermission() != NotifyPermission.granted) return false;
  final options = web.NotificationOptions(
    body: body,
    tag: 'calestracker-reminder',
    icon: 'icons/icon-192.png',
  );
  // Android / PWA installée : seule la voie service worker est autorisée.
  try {
    final container = web.window.navigator.serviceWorker;
    final reg = await container.ready.toDart.timeout(
      const Duration(seconds: 2),
    );
    await reg.showNotification(title, options).toDart;
    return true;
  } catch (_) {
    // Pas de service worker actif : notification classique.
  }
  try {
    web.Notification(title, options);
    return true;
  } catch (_) {
    return false;
  }
}

void setBrowserThemeColor(int argb) {
  final hex = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  try {
    final metas = web.document.querySelectorAll('meta[name="theme-color"]');
    for (var i = 0; i < metas.length; i++) {
      final m = metas.item(i) as web.Element?;
      // Le thème choisi dans l'app prime sur celui du système.
      m?.removeAttribute('media');
      m?.setAttribute('content', '#$hex');
    }
  } catch (_) {}
}
