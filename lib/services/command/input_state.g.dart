// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'input_state.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$inputStateHash() => r'2cdce27eb22bfcc7f57cbb8b88b7b14d1ed90363';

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

abstract class _$InputState
    extends BuildlessAutoDisposeNotifier<InputStateModel> {
  late final String id;

  InputStateModel build(String id);
}

/// High-frequency state of one command prompt.
///
/// The field controller owns the text. This notifier carries what the hub has
/// to decide on as the user types: whether Enter may appear, which error
/// belongs under the field, and which existing-name candidate is highlighted.
/// The provider is keyed by a prompt id so each tab keeps its own state.
///
/// Copied from [InputState].
@ProviderFor(InputState)
const inputStateProvider = InputStateFamily();

/// High-frequency state of one command prompt.
///
/// The field controller owns the text. This notifier carries what the hub has
/// to decide on as the user types: whether Enter may appear, which error
/// belongs under the field, and which existing-name candidate is highlighted.
/// The provider is keyed by a prompt id so each tab keeps its own state.
///
/// Copied from [InputState].
class InputStateFamily extends Family<InputStateModel> {
  /// High-frequency state of one command prompt.
  ///
  /// The field controller owns the text. This notifier carries what the hub has
  /// to decide on as the user types: whether Enter may appear, which error
  /// belongs under the field, and which existing-name candidate is highlighted.
  /// The provider is keyed by a prompt id so each tab keeps its own state.
  ///
  /// Copied from [InputState].
  const InputStateFamily();

  /// High-frequency state of one command prompt.
  ///
  /// The field controller owns the text. This notifier carries what the hub has
  /// to decide on as the user types: whether Enter may appear, which error
  /// belongs under the field, and which existing-name candidate is highlighted.
  /// The provider is keyed by a prompt id so each tab keeps its own state.
  ///
  /// Copied from [InputState].
  InputStateProvider call(String id) {
    return InputStateProvider(id);
  }

  @override
  InputStateProvider getProviderOverride(
    covariant InputStateProvider provider,
  ) {
    return call(provider.id);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'inputStateProvider';
}

/// High-frequency state of one command prompt.
///
/// The field controller owns the text. This notifier carries what the hub has
/// to decide on as the user types: whether Enter may appear, which error
/// belongs under the field, and which existing-name candidate is highlighted.
/// The provider is keyed by a prompt id so each tab keeps its own state.
///
/// Copied from [InputState].
class InputStateProvider
    extends AutoDisposeNotifierProviderImpl<InputState, InputStateModel> {
  /// High-frequency state of one command prompt.
  ///
  /// The field controller owns the text. This notifier carries what the hub has
  /// to decide on as the user types: whether Enter may appear, which error
  /// belongs under the field, and which existing-name candidate is highlighted.
  /// The provider is keyed by a prompt id so each tab keeps its own state.
  ///
  /// Copied from [InputState].
  InputStateProvider(String id)
    : this._internal(
        () => InputState()..id = id,
        from: inputStateProvider,
        name: r'inputStateProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$inputStateHash,
        dependencies: InputStateFamily._dependencies,
        allTransitiveDependencies: InputStateFamily._allTransitiveDependencies,
        id: id,
      );

  InputStateProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.id,
  }) : super.internal();

  final String id;

  @override
  InputStateModel runNotifierBuild(covariant InputState notifier) {
    return notifier.build(id);
  }

  @override
  Override overrideWith(InputState Function() create) {
    return ProviderOverride(
      origin: this,
      override: InputStateProvider._internal(
        () => create()..id = id,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        id: id,
      ),
    );
  }

  @override
  AutoDisposeNotifierProviderElement<InputState, InputStateModel>
  createElement() {
    return _InputStateProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is InputStateProvider && other.id == id;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, id.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin InputStateRef on AutoDisposeNotifierProviderRef<InputStateModel> {
  /// The parameter `id` of this provider.
  String get id;
}

class _InputStateProviderElement
    extends AutoDisposeNotifierProviderElement<InputState, InputStateModel>
    with InputStateRef {
  _InputStateProviderElement(super.provider);

  @override
  String get id => (origin as InputStateProvider).id;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
