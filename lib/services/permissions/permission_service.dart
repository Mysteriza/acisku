import 'package:flutter/services.dart';

import '../notifications/notification_service.dart';
import '../voice/speech_service.dart';

/// Permission requests that do require user approval on Android.
///
/// Each permission is requested via the plugin's official API, so a dialog appears
/// is an operating system dialog — not an application-generated dialog:
///
/// - Notifications → `flutter_local_notifications` (`POST_NOTIFICATIONS`,
///   Android 13+).
/// - Microphone → `speech_to_text` (`RECORD_AUDIO`), requested when the machine
///   voice recognition is initialized.
///
/// Other permissions in manifest (`INTERNET`, `ACCESS_NETWORK_STATE`,
/// `USE_BIOMETRIC`) has normal status and has no permission dialog.
class PermissionService {
  PermissionService({NotificationService? notification, SpeechService? sound})
    : _notification = notification ?? NotificationService(),
      _sound = sound ?? SpeechService();

  final NotificationService _notification;
  final SpeechService _sound;

  /// Channel to `MainActivity` to read permission status without dialog.
  static const MethodChannel _channel = MethodChannel('acisku/permission');

  /// Returns `true` if notifications are allowed.
  Future<bool> requestNotification() async {
    try {
      await _notification.prepare();
      return await _notification.requestPermission();
    } on Object {
      return false;
    }
  }

  /// Returns `true` if the microphone is permitted and can be used.
  Future<bool> requestMicrophone() async {
    try {
      return await _sound.prepare(momentDone: () {});
    } on Object {
      return false;
    }
  }

  /// Current permission status, without bringing up any dialog.
  ///
  /// `null` means the state cannot be read (e.g. when unit testing without
  /// Android platform). The caller should treat this as "not yet
  /// known", not "not yet permitted".
  Future<({bool notification, bool microphone, bool accessNotification})?>
  status() async {
    try {
      final results = await _channel.invokeMapMethod<String, dynamic>('status');
      if (results == null) return null;
      return (
        notification: results['notifications'] == true,
        microphone: results['microphone'] == true,
        accessNotification: results['notificationAccess'] == true,
      );
    } on Object {
      return null;
    }
  }

  /// Opens the system's "Access notifications" screen.
  ///
  /// Notification access has no permission dialog, so the only way is
  /// takes users to Android Settings. `false` means the screen is not
  /// can be opened on this device.
  Future<bool> openAccessNotification() async {
    try {
      return await _channel.invokeMethod<bool>('openNotificationAccess') ??
          false;
    } on Object {
      return false;
    }
  }

  /// Open the HP's **Voice input** screen.
  ///
  /// The voice recognition language and language packs can only be set there,
  /// not from within the application. `false` means the screen cannot be opened.
  Future<bool> openSettingsSound() async {
    try {
      return await _channel.invokeMethod<bool>('openVoiceInputSettings') ??
          false;
    } on Object {
      return false;
    }
  }
}
