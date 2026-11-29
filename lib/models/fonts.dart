import 'package:freezed_annotation/freezed_annotation.dart';

part 'fonts.freezed.dart';

/// Where a searched font folder came from.
///
/// Only [user] and [imported] are editable; the rest are shown so the user can
/// see the whole search path instead of guessing why a face was picked up.
enum ShxFontOrigin { drawing, imported, user, detected, environment }

/// What a scan found in one folder.
enum ShxDirectoryStatus { ready, empty, missing, unreadable }

@freezed
abstract class ShxFontDirectoryModel with _$ShxFontDirectoryModel {
  const ShxFontDirectoryModel._();

  const factory ShxFontDirectoryModel({
    required String path,
    required ShxFontOrigin origin,
    @Default(ShxDirectoryStatus.ready) ShxDirectoryStatus status,
    @Default(0) int fontCount,
  }) = _ShxFontDirectoryModel;

  /// True when the folder lives under the application support directory.
  bool get isManaged => origin == ShxFontOrigin.imported;

  /// True when removing it would edit the drawings or the install, not the
  /// settings file.
  bool get isReadOnly => origin != ShxFontOrigin.user;
}

/// State of the SHX lookup for the open drawings.
///
/// [revision] changes whenever the font table changes, so a canvas can rebuild
/// without watching the table itself.
@freezed
abstract class ShxFontsModel with _$ShxFontsModel {
  const ShxFontsModel._();

  const factory ShxFontsModel({
    @Default(0) int revision,
    @Default([]) List<ShxFontDirectoryModel> directories,
    @Default(0) int loadedFamilies,
    @Default([]) List<String> families,
    @Default([]) List<String> missingMainFonts,
    @Default([]) List<String> missingBigFonts,
    @Default([]) List<String> warnings,
    @Default(false) bool scanning,
    String? drawingPath,
  }) = _ShxFontsModel;

  bool get hasMissing => missingMainFonts.isNotEmpty;
}
