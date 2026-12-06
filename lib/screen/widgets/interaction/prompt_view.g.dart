// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prompt_view.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$pendingPromptHash() => r'432fe0a7950b8dd8d4769177147edc30dfd9510e';

/// The prompt the active tab is answering, or null when nothing is waiting.
///
/// Command prompts and form prompts both register a pending request with the
/// command line, so this one value is the question the user sees. The answer
/// side — text, candidates, Enter — is [CommandPromptInput].
///
/// Copied from [pendingPrompt].
@ProviderFor(pendingPrompt)
final pendingPromptProvider = AutoDisposeProvider<CommandPromptModel?>.internal(
  pendingPrompt,
  name: r'pendingPromptProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pendingPromptHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef PendingPromptRef = AutoDisposeProviderRef<CommandPromptModel?>;
String _$commandPromptInputHash() =>
    r'4f4e60d4e57a5dec9fdfbff64099e5aba0704f9f';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

abstract class _$CommandPromptInput
    extends BuildlessAutoDisposeNotifier<CommandInputView> {
  late final CommandPromptState prompt;

  CommandInputView build(CommandPromptState prompt);
}

/// Republishes a prompt's field state as a provider value.
///
/// [CommandPromptState] is a plain object owned by the command run or by a
/// form prompt, so it cannot be watched directly. This provider follows its
/// listener and hands the field text, candidates and Enter state to the UI.
///
/// Copied from [CommandPromptInput].
@ProviderFor(CommandPromptInput)
const commandPromptInputProvider = CommandPromptInputFamily();

/// Republishes a prompt's field state as a provider value.
///
/// [CommandPromptState] is a plain object owned by the command run or by a
/// form prompt, so it cannot be watched directly. This provider follows its
/// listener and hands the field text, candidates and Enter state to the UI.
///
/// Copied from [CommandPromptInput].
class CommandPromptInputFamily extends Family<CommandInputView> {
  /// Republishes a prompt's field state as a provider value.
  ///
  /// [CommandPromptState] is a plain object owned by the command run or by a
  /// form prompt, so it cannot be watched directly. This provider follows its
  /// listener and hands the field text, candidates and Enter state to the UI.
  ///
  /// Copied from [CommandPromptInput].
  const CommandPromptInputFamily();

  /// Republishes a prompt's field state as a provider value.
  ///
  /// [CommandPromptState] is a plain object owned by the command run or by a
  /// form prompt, so it cannot be watched directly. This provider follows its
  /// listener and hands the field text, candidates and Enter state to the UI.
  ///
  /// Copied from [CommandPromptInput].
  CommandPromptInputProvider call(CommandPromptState prompt) {
    return CommandPromptInputProvider(prompt);
  }

  @override
  CommandPromptInputProvider getProviderOverride(
    covariant CommandPromptInputProvider provider,
  ) {
    return call(provider.prompt);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'commandPromptInputProvider';
}

/// Republishes a prompt's field state as a provider value.
///
/// [CommandPromptState] is a plain object owned by the command run or by a
/// form prompt, so it cannot be watched directly. This provider follows its
/// listener and hands the field text, candidates and Enter state to the UI.
///
/// Copied from [CommandPromptInput].
class CommandPromptInputProvider
    extends
        AutoDisposeNotifierProviderImpl<CommandPromptInput, CommandInputView> {
  /// Republishes a prompt's field state as a provider value.
  ///
  /// [CommandPromptState] is a plain object owned by the command run or by a
  /// form prompt, so it cannot be watched directly. This provider follows its
  /// listener and hands the field text, candidates and Enter state to the UI.
  ///
  /// Copied from [CommandPromptInput].
  CommandPromptInputProvider(CommandPromptState prompt)
    : this._internal(
        () => CommandPromptInput()..prompt = prompt,
        from: commandPromptInputProvider,
        name: r'commandPromptInputProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$commandPromptInputHash,
        dependencies: CommandPromptInputFamily._dependencies,
        allTransitiveDependencies:
            CommandPromptInputFamily._allTransitiveDependencies,
        prompt: prompt,
      );

  CommandPromptInputProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.prompt,
  }) : super.internal();

  final CommandPromptState prompt;

  @override
  CommandInputView runNotifierBuild(covariant CommandPromptInput notifier) {
    return notifier.build(prompt);
  }

  @override
  Override overrideWith(CommandPromptInput Function() create) {
    return ProviderOverride(
      origin: this,
      override: CommandPromptInputProvider._internal(
        () => create()..prompt = prompt,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        prompt: prompt,
      ),
    );
  }

  @override
  AutoDisposeNotifierProviderElement<CommandPromptInput, CommandInputView>
  createElement() {
    return _CommandPromptInputProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CommandPromptInputProvider && other.prompt == prompt;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, prompt.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin CommandPromptInputRef
    on AutoDisposeNotifierProviderRef<CommandInputView> {
  /// The parameter `prompt` of this provider.
  CommandPromptState get prompt;
}

class _CommandPromptInputProviderElement
    extends
        AutoDisposeNotifierProviderElement<CommandPromptInput, CommandInputView>
    with CommandPromptInputRef {
  _CommandPromptInputProviderElement(super.provider);

  @override
  CommandPromptState get prompt =>
      (origin as CommandPromptInputProvider).prompt;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
