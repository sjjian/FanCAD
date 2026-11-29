// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shx_fonts.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$shxFontsNotifierHash() => r'bf54886e9eaa61e5ae72dd30a4a870193fd20dbd';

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
