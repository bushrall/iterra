import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Whether the screens run on the backend or on the built-in demo data.
///
/// The app is always [live]. [demo] exists for the tests and screenshots
/// written before the backend: the other people answer by themselves there,
/// and the pages offer shortcuts (a demo account, a simulated scan) that the
/// live app must not show.
enum AppMode { live, demo }

extension AppModeContext on BuildContext {
  bool get isLive => read<AppMode>() == AppMode.live;
}
