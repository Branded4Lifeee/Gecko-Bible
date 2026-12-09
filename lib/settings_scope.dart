import 'package:flutter/widgets.dart';

import 'settings.dart';

/// Hands the [Settings] to screens that only need to look at them once, such
/// as the picture of a verse, which is drawn in the widget's look.
class SettingsScope extends InheritedWidget {
  const SettingsScope({
    super.key,
    required this.settings,
    required super.child,
  });

  final Settings settings;

  /// The settings, or null where nothing above holds them, as in some tests.
  /// Does not ask to be told when they change.
  static Settings? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()?.settings;

  @override
  bool updateShouldNotify(SettingsScope oldWidget) =>
      settings != oldWidget.settings;
}
