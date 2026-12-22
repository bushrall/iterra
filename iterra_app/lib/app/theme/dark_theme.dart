import 'package:material_ui/material_ui.dart';

import '../../editorial/design/ed_palette.dart';
import 'app_colors.dart';
import 'app_theme.dart';

/// Dark theme: pure black ground, cool-blue primary.
/// Colour roles live in [AppColorTokens.dark].
///
/// With [editorial], the editorial redesign's roles ([EdTokens.dark]) and type.
ThemeData buildDarkTheme({bool arabic = false, bool editorial = false}) =>
    AppTheme.build(editorial ? EdTokens.dark : AppColorTokens.dark, arabic: arabic, editorial: editorial);
