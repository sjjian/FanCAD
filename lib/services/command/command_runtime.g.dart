// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'command_runtime.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$commandRuntimeHash() => r'6103caf0cd60d89ae77ae6f16b619bb73fe5ba49';

/// The command sessions of every open drawing tab.
///
/// One drawing may wait for a point while another draws, so the runtime keeps
/// its state per [DocumentSession.id] instead of exposing one global "running
/// command". The workspace mirrors the active tab's session into its own state
/// for the UI, and closes a tab's session without touching its neighbours.
///
/// Copied from [CommandRuntime].
@ProviderFor(CommandRuntime)
final commandRuntimeProvider =
    NotifierProvider<CommandRuntime, CommandRuntimeModel>.internal(
      CommandRuntime.new,
      name: r'commandRuntimeProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$commandRuntimeHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$CommandRuntime = Notifier<CommandRuntimeModel>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
