/// Component sizes shared across the app.
abstract final class AppDimensions {
  // Buttons
  static const double buttonHeight = 52;
  static const double buttonHeightSmall = 40;
  static const double buttonHeightCompact = 44;

  // Inputs
  static const double inputHeight = 50;
  static const double searchHeight = 50;
  static const double textAreaMinHeight = 110;

  // Icons
  static const double iconXs = 14;
  static const double iconSm = 18;
  static const double iconMd = 22;
  static const double iconLg = 28;
  static const double iconButton = 42;
  static const double iconButtonSmall = 34;
  static const double minTouchTarget = 44;

  // Chips & labels
  static const double chipHeight = 36;
  static const double labelHeight = 22;

  // Navigation
  static const double topBarHeight = 56;
  static const double dockHeight = 62;
  static const double dockItem = 50;
  static const double dockBottomGap = 24;
  static const double dockClearance = 110; // scroll padding under the dock
  static const double actionBarClearance = 112; // scroll padding under the sticky action bar

  // Cards & media
  static const double heroCardWidth = 258;
  static const double railCardWidth = 132;
  static const double catalogueThumb = 72;
  static const double rowThumb = 60;
  static const double avatar = 40;
  static const double avatarLarge = 54;
  static const double avatarXL = 92;
  static const double productGalleryHeight = 440;
  static const double mapHeight = 130;
  static const double sheetMaxHeightFactor = .88;

  // Handover
  static const double qrSize = 228;
  static const double viewfinderHeight = 330;
  static const double sealSize = 140;
  static const double otpBoxWidth = 46;
  static const double otpBoxHeight = 58;
  static const double keypadKeyHeight = 56;

  /// Max content width so the layout stays phone-shaped on tablets.
  static const double maxContentWidth = 560;
}
