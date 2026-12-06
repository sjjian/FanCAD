// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'command_runs.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$commandRunsHash() => r'32be10d14fff9998f951fc4bec3faeab821163f0';

/// The shared command runtime for the current provider container.
///
/// The workbench binds it to `CommandInteractionHost` so the runtime can build
/// interactive input and tear down tools.
///
/// Copied from [commandRuns].
@ProviderFor(commandRuns)
final commandRunsProvider = Provider<CommandRuns>.internal(
  commandRuns,
  name: r'commandRunsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$commandRunsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CommandRunsRef = ProviderRef<CommandRuns>;
String _$commandViewHash() => r'1d89f38121f84dd95b341a88fb0448cc8a435f38';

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

abstract class _$CommandView
    extends BuildlessAutoDisposeNotifier<CommandState> {
  late final String tabId;

  CommandState build(String tabId);
}

/// The command state the UI renders for one drawing tab.
///
/// This is a thin projection of the cached [CommandRun]. It exists so
/// widgets can watch a state slice instead of reaching into the runtime and
/// listening to internal prompt objects.
///
/// Copied from [CommandView].
@ProviderFor(CommandView)
const commandViewProvider = CommandViewFamily();

/// The command state the UI renders for one drawing tab.
///
/// This is a thin projection of the cached [CommandRun]. It exists so
/// widgets can watch a state slice instead of reaching into the runtime and
/// listening to internal prompt objects.
///
/// Copied from [CommandView].
class CommandViewFamily extends Family<CommandState> {
  /// The command state the UI renders for one drawing tab.
  ///
  /// This is a thin projection of the cached [CommandRun]. It exists so
  /// widgets can watch a state slice instead of reaching into the runtime and
  /// listening to internal prompt objects.
  ///
  /// Copied from [CommandView].
  const CommandViewFamily();

  /// The command state the UI renders for one drawing tab.
  ///
  /// This is a thin projection of the cached [CommandRun]. It exists so
  /// widgets can watch a state slice instead of reaching into the runtime and
  /// listening to internal prompt objects.
  ///
  /// Copied from [CommandView].
  CommandViewProvider call(String tabId) {
    return CommandViewProvider(tabId);
  }

  @override
  CommandViewProvider getProviderOverride(
    covariant CommandViewProvider provider,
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
  String? get name => r'commandViewProvider';
}

/// The command state the UI renders for one drawing tab.
///
/// This is a thin projection of the cached [CommandRun]. It exists so
/// widgets can watch a state slice instead of reaching into the runtime and
/// listening to internal prompt objects.
///
/// Copied from [CommandView].
class CommandViewProvider
    extends AutoDisposeNotifierProviderImpl<CommandView, CommandState> {
  /// The command state the UI renders for one drawing tab.
  ///
  /// This is a thin projection of the cached [CommandRun]. It exists so
  /// widgets can watch a state slice instead of reaching into the runtime and
  /// listening to internal prompt objects.
  ///
  /// Copied from [CommandView].
  CommandViewProvider(String tabId)
    : this._internal(
        () => CommandView()..tabId = tabId,
        from: commandViewProvider,
        name: r'commandViewProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$commandViewHash,
        dependencies: CommandViewFamily._dependencies,
        allTransitiveDependencies: CommandViewFamily._allTransitiveDependencies,
        tabId: tabId,
      );

  CommandViewProvider._internal(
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
  CommandState runNotifierBuild(covariant CommandView notifier) {
    return notifier.build(tabId);
  }

  @override
  Override overrideWith(CommandView Function() create) {
    return ProviderOverride(
      origin: this,
      override: CommandViewProvider._internal(
        () => create()..tabId = tabId,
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
  AutoDisposeNotifierProviderElement<CommandView, CommandState>
  createElement() {
    return _CommandViewProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CommandViewProvider && other.tabId == tabId;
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
mixin CommandViewRef on AutoDisposeNotifierProviderRef<CommandState> {
  /// The parameter `tabId` of this provider.
  String get tabId;
}

class _CommandViewProviderElement
    extends AutoDisposeNotifierProviderElement<CommandView, CommandState>
    with CommandViewRef {
  _CommandViewProviderElement(super.provider);

  @override
  String get tabId => (origin as CommandViewProvider).tabId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
