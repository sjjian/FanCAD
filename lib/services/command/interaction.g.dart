// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'interaction.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$tabInteractionHash() => r'eebe55e1df3eb005f6ccca587c66f1765cd7dda5';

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

abstract class _$TabInteraction
    extends BuildlessAutoDisposeNotifier<InteractionModel?> {
  late final String tabId;

  InteractionModel? build(String tabId);
}

/// The one interaction a drawing tab is answering, if any.
///
/// The state is immutable and screen-only: hub, guide and canvas subscribe to
/// slices of it and send events back here. The runtime only sees the
/// [CommandStep] this notifier completes with.
///
/// Copied from [TabInteraction].
@ProviderFor(TabInteraction)
const tabInteractionProvider = TabInteractionFamily();

/// The one interaction a drawing tab is answering, if any.
///
/// The state is immutable and screen-only: hub, guide and canvas subscribe to
/// slices of it and send events back here. The runtime only sees the
/// [CommandStep] this notifier completes with.
///
/// Copied from [TabInteraction].
class TabInteractionFamily extends Family<InteractionModel?> {
  /// The one interaction a drawing tab is answering, if any.
  ///
  /// The state is immutable and screen-only: hub, guide and canvas subscribe to
  /// slices of it and send events back here. The runtime only sees the
  /// [CommandStep] this notifier completes with.
  ///
  /// Copied from [TabInteraction].
  const TabInteractionFamily();

  /// The one interaction a drawing tab is answering, if any.
  ///
  /// The state is immutable and screen-only: hub, guide and canvas subscribe to
  /// slices of it and send events back here. The runtime only sees the
  /// [CommandStep] this notifier completes with.
  ///
  /// Copied from [TabInteraction].
  TabInteractionProvider call(String tabId) {
    return TabInteractionProvider(tabId);
  }

  @override
  TabInteractionProvider getProviderOverride(
    covariant TabInteractionProvider provider,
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
  String? get name => r'tabInteractionProvider';
}

/// The one interaction a drawing tab is answering, if any.
///
/// The state is immutable and screen-only: hub, guide and canvas subscribe to
/// slices of it and send events back here. The runtime only sees the
/// [CommandStep] this notifier completes with.
///
/// Copied from [TabInteraction].
class TabInteractionProvider
    extends AutoDisposeNotifierProviderImpl<TabInteraction, InteractionModel?> {
  /// The one interaction a drawing tab is answering, if any.
  ///
  /// The state is immutable and screen-only: hub, guide and canvas subscribe to
  /// slices of it and send events back here. The runtime only sees the
  /// [CommandStep] this notifier completes with.
  ///
  /// Copied from [TabInteraction].
  TabInteractionProvider(String tabId)
    : this._internal(
        () => TabInteraction()..tabId = tabId,
        from: tabInteractionProvider,
        name: r'tabInteractionProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tabInteractionHash,
        dependencies: TabInteractionFamily._dependencies,
        allTransitiveDependencies:
            TabInteractionFamily._allTransitiveDependencies,
        tabId: tabId,
      );

  TabInteractionProvider._internal(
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
  InteractionModel? runNotifierBuild(covariant TabInteraction notifier) {
    return notifier.build(tabId);
  }

  @override
  Override overrideWith(TabInteraction Function() create) {
    return ProviderOverride(
      origin: this,
      override: TabInteractionProvider._internal(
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
  AutoDisposeNotifierProviderElement<TabInteraction, InteractionModel?>
  createElement() {
    return _TabInteractionProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TabInteractionProvider && other.tabId == tabId;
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
mixin TabInteractionRef on AutoDisposeNotifierProviderRef<InteractionModel?> {
  /// The parameter `tabId` of this provider.
  String get tabId;
}

class _TabInteractionProviderElement
    extends
        AutoDisposeNotifierProviderElement<TabInteraction, InteractionModel?>
    with TabInteractionRef {
  _TabInteractionProviderElement(super.provider);

  @override
  String get tabId => (origin as TabInteractionProvider).tabId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
