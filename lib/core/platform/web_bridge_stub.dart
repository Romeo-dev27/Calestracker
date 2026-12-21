import 'web_bridge.dart';

NotifyPermission notificationPermission() => NotifyPermission.unsupported;

Future<NotifyPermission> requestNotificationPermission() async =>
    NotifyPermission.unsupported;

/// Renvoie false : aucune notification système n'a été affichée.
Future<bool> showSystemNotification(String title, String body) async => false;

void setBrowserThemeColor(int argb) {}
