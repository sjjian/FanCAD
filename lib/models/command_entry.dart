import 'package:meta/meta.dart';

/// A command as the UI lists it.
///
/// The runtime descriptor carries handlers, risk and registered state; the
/// screen only needs the words and the ids. Keeping this projection in the app
/// layer is what lets `lib/screen` stay free of the command runtime.
@immutable
class CommandEntry {
  const CommandEntry({
    required this.id,
    required this.title,
    required this.category,
    this.description = '',
    this.aliases = const [],
    this.icon,
    this.defaultKeybinding,
    this.keybindings = const [],
    this.requiresDrawing = true,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final List<String> aliases;
  final String? icon;
  final String? defaultKeybinding;
  final List<String> keybindings;
  final bool requiresDrawing;
}
