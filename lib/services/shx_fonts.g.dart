// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shx_fonts.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$shxFontScanProbeHash() => r'99463aff77453f4be0da00592ed83d54c860e2c1';

/// See also [shxFontScanProbe].
@ProviderFor(shxFontScanProbe)
final shxFontScanProbeProvider = Provider<ShxFontScanProbe>.internal(
  shxFontScanProbe,
  name: r'shxFontScanProbeProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$shxFontScanProbeHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef ShxFontScanProbeRef = ProviderRef<ShxFontScanProbe>;
String _$shxFontsNotifierHash() => r'7d7bc0139601ea9ae971c9d08c4b7b8a3ded01c3';

/// Owns the SHX table the renderer and the commands read.
///
/// The table lives outside Riverpod state because it is a mutable cache of
/// parsed faces; [ShxFontsModel.revision] is what a canvas watches.
///
/// Copied from [ShxFontsNotifier].
@ProviderFor(ShxFontsNotifier)
final shxFontsNotifierProvider =
    NotifierProvider<ShxFontsNotifier, ShxFontsModel>.internal(
      ShxFontsNotifier.new,
      name: r'shxFontsNotifierProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$shxFontsNotifierHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$ShxFontsNotifier = Notifier<ShxFontsModel>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
