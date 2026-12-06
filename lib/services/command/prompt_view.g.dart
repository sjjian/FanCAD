// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prompt_view.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$pendingPromptHash() => r'c06fa64546fb6b34f18d3127fff11d146d7acf51';

/// The prompt waiting on the command line, derived from its pending request.
///
/// Production prompts also live in a prompt state. This covers direct
/// command-line requests, such as a test or a scripted host, without storing a
/// second copy of the prompt.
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
String _$promptAwaitingHash() => r'572c7cba01008c52fb908ad398f1e3343fe4a6c9';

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

/// Whether [tabId] is waiting for an answer right now.
///
/// Command prompts publish through the controller. Form prompts have no
/// command, so the pending request is the reactive signal that makes this
/// provider recompute when the form prompt opens, closes or is replaced.
///
/// Copied from [promptAwaiting].
@ProviderFor(promptAwaiting)
const promptAwaitingProvider = PromptAwaitingFamily();

/// Whether [tabId] is waiting for an answer right now.
///
/// Command prompts publish through the controller. Form prompts have no
/// command, so the pending request is the reactive signal that makes this
/// provider recompute when the form prompt opens, closes or is replaced.
///
/// Copied from [promptAwaiting].
class PromptAwaitingFamily extends Family<bool> {
  /// Whether [tabId] is waiting for an answer right now.
  ///
  /// Command prompts publish through the controller. Form prompts have no
  /// command, so the pending request is the reactive signal that makes this
  /// provider recompute when the form prompt opens, closes or is replaced.
  ///
  /// Copied from [promptAwaiting].
  const PromptAwaitingFamily();

  /// Whether [tabId] is waiting for an answer right now.
  ///
  /// Command prompts publish through the controller. Form prompts have no
  /// command, so the pending request is the reactive signal that makes this
  /// provider recompute when the form prompt opens, closes or is replaced.
  ///
  /// Copied from [promptAwaiting].
  PromptAwaitingProvider call(String tabId) {
    return PromptAwaitingProvider(tabId);
  }

  @override
  PromptAwaitingProvider getProviderOverride(
    covariant PromptAwaitingProvider provider,
  ) {
    return call(provider.tabId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'promptAwaitingProvider';
}

/// Whether [tabId] is waiting for an answer right now.
///
/// Command prompts publish through the controller. Form prompts have no
/// command, so the pending request is the reactive signal that makes this
/// provider recompute when the form prompt opens, closes or is replaced.
///
/// Copied from [promptAwaiting].
class PromptAwaitingProvider extends AutoDisposeProvider<bool> {
  /// Whether [tabId] is waiting for an answer right now.
  ///
  /// Command prompts publish through the controller. Form prompts have no
  /// command, so the pending request is the reactive signal that makes this
  /// provider recompute when the form prompt opens, closes or is replaced.
  ///
  /// Copied from [promptAwaiting].
  PromptAwaitingProvider(String tabId)
    : this._internal(
        (ref) => promptAwaiting(ref as PromptAwaitingRef, tabId),
        from: promptAwaitingProvider,
        name: r'promptAwaitingProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$promptAwaitingHash,
        dependencies: PromptAwaitingFamily._dependencies,
        allTransitiveDependencies:
            PromptAwaitingFamily._allTransitiveDependencies,
        tabId: tabId,
      );

  PromptAwaitingProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.tabId,
  }) : super.internal();

  final String tabId;

  @override
  Override overrideWith(bool Function(PromptAwaitingRef provider) create) {
    return ProviderOverride(
      origin: this,
      override: PromptAwaitingProvider._internal(
        (ref) => create(ref as PromptAwaitingRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        tabId: tabId,
      ),
    );
  }

  @override
  AutoDisposeProviderElement<bool> createElement() {
    return _PromptAwaitingProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PromptAwaitingProvider && other.tabId == tabId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, tabId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin PromptAwaitingRef on AutoDisposeProviderRef<bool> {
  /// The parameter `tabId` of this provider.
  String get tabId;
}

class _PromptAwaitingProviderElement extends AutoDisposeProviderElement<bool>
    with PromptAwaitingRef {
  _PromptAwaitingProviderElement(super.provider);

  @override
  String get tabId => (origin as PromptAwaitingProvider).tabId;
}

String _$promptViewHash() => r'23e4bbd32ebafa90ea0ba573c77e36a45369d8c2';

abstract class _$PromptView
    extends BuildlessAutoDisposeNotifier<PromptSnapshot> {
  late final CommandPromptState prompt;

  PromptSnapshot build(CommandPromptState prompt);
}

/// Rebuilds a prompt's host when its state changes.
///
/// Command sessions already rebuild through [CommandView]; this provider is for
/// prompts opened outside a command, such as the block or layer name picker a
/// form asks for. It only republishes [CommandPromptState.view] and
/// [CommandPromptState.prompt]; the state itself stays owned by the command
/// controller or the workspace.
///
/// Copied from [PromptView].
@ProviderFor(PromptView)
const promptViewProvider = PromptViewFamily();

/// Rebuilds a prompt's host when its state changes.
///
/// Command sessions already rebuild through [CommandView]; this provider is for
/// prompts opened outside a command, such as the block or layer name picker a
/// form asks for. It only republishes [CommandPromptState.view] and
/// [CommandPromptState.prompt]; the state itself stays owned by the command
/// controller or the workspace.
///
/// Copied from [PromptView].
class PromptViewFamily extends Family<PromptSnapshot> {
  /// Rebuilds a prompt's host when its state changes.
  ///
  /// Command sessions already rebuild through [CommandView]; this provider is for
  /// prompts opened outside a command, such as the block or layer name picker a
  /// form asks for. It only republishes [CommandPromptState.view] and
  /// [CommandPromptState.prompt]; the state itself stays owned by the command
  /// controller or the workspace.
  ///
  /// Copied from [PromptView].
  const PromptViewFamily();

  /// Rebuilds a prompt's host when its state changes.
  ///
  /// Command sessions already rebuild through [CommandView]; this provider is for
  /// prompts opened outside a command, such as the block or layer name picker a
  /// form asks for. It only republishes [CommandPromptState.view] and
  /// [CommandPromptState.prompt]; the state itself stays owned by the command
  /// controller or the workspace.
  ///
  /// Copied from [PromptView].
  PromptViewProvider call(CommandPromptState prompt) {
    return PromptViewProvider(prompt);
  }

  @override
  PromptViewProvider getProviderOverride(
    covariant PromptViewProvider provider,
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
  String? get name => r'promptViewProvider';
}

/// Rebuilds a prompt's host when its state changes.
///
/// Command sessions already rebuild through [CommandView]; this provider is for
/// prompts opened outside a command, such as the block or layer name picker a
/// form asks for. It only republishes [CommandPromptState.view] and
/// [CommandPromptState.prompt]; the state itself stays owned by the command
/// controller or the workspace.
///
/// Copied from [PromptView].
class PromptViewProvider
    extends AutoDisposeNotifierProviderImpl<PromptView, PromptSnapshot> {
  /// Rebuilds a prompt's host when its state changes.
  ///
  /// Command sessions already rebuild through [CommandView]; this provider is for
  /// prompts opened outside a command, such as the block or layer name picker a
  /// form asks for. It only republishes [CommandPromptState.view] and
  /// [CommandPromptState.prompt]; the state itself stays owned by the command
  /// controller or the workspace.
  ///
  /// Copied from [PromptView].
  PromptViewProvider(CommandPromptState prompt)
    : this._internal(
        () => PromptView()..prompt = prompt,
        from: promptViewProvider,
        name: r'promptViewProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$promptViewHash,
        dependencies: PromptViewFamily._dependencies,
        allTransitiveDependencies: PromptViewFamily._allTransitiveDependencies,
        prompt: prompt,
      );

  PromptViewProvider._internal(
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
  PromptSnapshot runNotifierBuild(covariant PromptView notifier) {
    return notifier.build(prompt);
  }

  @override
  Override overrideWith(PromptView Function() create) {
    return ProviderOverride(
      origin: this,
      override: PromptViewProvider._internal(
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
  AutoDisposeNotifierProviderElement<PromptView, PromptSnapshot>
  createElement() {
    return _PromptViewProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PromptViewProvider && other.prompt == prompt;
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
mixin PromptViewRef on AutoDisposeNotifierProviderRef<PromptSnapshot> {
  /// The parameter `prompt` of this provider.
  CommandPromptState get prompt;
}

class _PromptViewProviderElement
    extends AutoDisposeNotifierProviderElement<PromptView, PromptSnapshot>
    with PromptViewRef {
  _PromptViewProviderElement(super.provider);

  @override
  CommandPromptState get prompt => (origin as PromptViewProvider).prompt;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
