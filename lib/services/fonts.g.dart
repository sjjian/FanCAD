// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fonts.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$fontsNotifierHash() => r'5264be4c8eaa2658c541b5fee16ea2feb77bd251';

/// SHX font folders and the FanCAD font library they feed.
///
/// The renderer only reads `<support>/fonts` (the library).
/// [FontsModel.activeDirectory] is copied into it; the folder is a reference,
/// the library is the working copy. Rebuilding deletes the library, copies the
/// `.shx` files of the active folder, then rescans.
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
String _$fontSourceCountsHash() => r'1a2681c5e4c59bb7d6750b38e6c100a92d04493f';

/// Runtime `.shx` count for each known font folder.
///
/// Kept out of [FontsModel] because it is disk state, not a preference.
///
/// Copied from [FontSourceCounts].
@ProviderFor(FontSourceCounts)
final fontSourceCountsProvider =
    NotifierProvider<FontSourceCounts, ShxFontCountsModel>.internal(
      FontSourceCounts.new,
      name: r'fontSourceCountsProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$fontSourceCountsHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$FontSourceCounts = Notifier<ShxFontCountsModel>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
