// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fonts.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$fontsNotifierHash() => r'add69aa98703964de2367611f8d26e01fe40cb31';

/// Font folders the user chose, persisted in `settings.json`.
///
/// Every write also rescans the SHX lookup so an open drawing repaints with the
/// new face immediately; there is no restart and no Save button.
///
/// Copied from [FontsNotifier].
@ProviderFor(FontsNotifier)
final fontsNotifierProvider =
    NotifierProvider<FontsNotifier, FontsModel>.internal(
      FontsNotifier.new,
      name: r'fontsNotifierProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$fontsNotifierHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$FontsNotifier = Notifier<FontsModel>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
