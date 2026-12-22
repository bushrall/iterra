/// The two visual versions of Iterra.
///
/// * [legacy]: the original Sprint 1 MVP ("Plum & Silver"), unchanged.
/// * [editorial]: the editorial redesign (oversized type, photography,
///   floating controls) in `lib/editorial/`.
///
/// Both run on the same router, controllers, Cubit, repositories, local
/// database and strings; only the presentation layer differs. Switch in
/// Settings → Design, or start the app with
/// `--dart-define=ITERRA_DESIGN=legacy`.
enum AppDesign {
  legacy,
  editorial;

  bool get isEditorial => this == editorial;

  /// The version the app starts with (`--dart-define=ITERRA_DESIGN=…`).
  static const AppDesign launchDefault =
      String.fromEnvironment('ITERRA_DESIGN', defaultValue: 'editorial') == 'legacy' ? legacy : editorial;
}
