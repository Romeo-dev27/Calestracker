/// Accès aux API du navigateur (notifications, couleur de la barre système).
/// Sur mobile / desktop natif, ces fonctions ne font rien (stub).
library;

export 'web_bridge_stub.dart'
    if (dart.library.js_interop) 'web_bridge_web.dart';

/// État de la permission de notification.
enum NotifyPermission { granted, denied, prompt, unsupported }
