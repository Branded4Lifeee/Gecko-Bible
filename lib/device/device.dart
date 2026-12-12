import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What only the phone itself can do: share, keep files and remind.
/// Talks to android_kotlin/DeviceChannel.kt.
class Device {
  const Device();

  static const channel = MethodChannel('gecko/device');

  /// What the phone says about where it is: the country of its mobile network
  /// and SIM, its time zone and its language region. Needs no permission.
  Future<Map<String, String>> region() async =>
      await channel.invokeMapMethod<String, String>('region') ?? const {};

  /// Opens the phone's list of apps to send [text] to.
  Future<void> share(String text) =>
      channel.invokeMethod<void>('share', {'text': text});

  /// Opens the phone's list of apps to send the picture of that [name] in the
  /// app's share folder to.
  Future<void> sharePicture(String name) =>
      channel.invokeMethod<void>('sharePicture', {'name': name});

  /// Opens the phone's list of apps to send the file of that [name] in the
  /// app's share folder to. [type] is its kind, such as application/pdf.
  Future<void> shareFile(String name, String type) =>
      channel.invokeMethod<void>('shareFile', {'name': name, 'type': type});

  /// Asks where to keep a new file and writes it. False if the reader backed
  /// out.
  Future<bool> saveFile(String name, String text) async =>
      await channel.invokeMethod<bool>('save', {'name': name, 'text': text}) ??
      false;

  /// Asks for a file and returns its text, or null if the reader backed out.
  Future<String?> openFile() => channel.invokeMethod<String>('open');

  /// Asks to show notifications. False if the phone will not.
  Future<bool> allowNotifications() async =>
      await channel.invokeMethod<bool>('allowNotifications') ?? false;

  Future<void> openNotificationSettings() =>
      channel.invokeMethod<void>('notificationSettings');

  /// Whether the phone has a screen lock that can guard the notes.
  Future<bool> canLock() async =>
      await channel.invokeMethod<bool>('canLock') ?? false;

  /// Asks for the phone's fingerprint, face or screen lock. True once given.
  Future<bool> unlock(String title, String subtitle) async =>
      await channel.invokeMethod<bool>('unlock', {
        'title': title,
        'subtitle': subtitle,
      }) ??
      false;

  /// A reminder every day, [minutes] after midnight; null turns it off.
  Future<void> setReminder(int? minutes) =>
      channel.invokeMethod<void>('reminder', {'minutes': minutes});
}

/// Hands the [Device] to every screen; none where there is no phone to ask.
class DeviceScope extends InheritedWidget {
  const DeviceScope({super.key, required this.device, required super.child});

  final Device? device;

  static Device? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeviceScope>()?.device;

  @override
  bool updateShouldNotify(DeviceScope oldWidget) => device != oldWidget.device;
}
