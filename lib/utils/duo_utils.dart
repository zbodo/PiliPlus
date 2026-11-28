import 'dart:io' show Platform;

import 'package:flutter/widgets.dart' show EdgeInsets;

/// 判定为 iPhone Duo 右侧系统区域所需的最小 `viewPadding.right`。
/// 实测外屏为 84；普通 iPhone 横屏的刘海侧约 59 且两侧对称。
const double _kDockMinInset = 72.0;

/// 右侧安全区是不是 iPhone Duo 那种“只占右边的系统控件条”。
/// 普通 iPhone 横屏两侧安全区对称（左侧也非零），不会命中。
bool isRightSystemStrip(EdgeInsets viewPadding) =>
    Platform.isIOS &&
    viewPadding.right >= _kDockMinInset &&
    viewPadding.left < 8;

/// 左侧安全区是不是 iPhone Duo 那种“只占左边的系统控件条”（右横屏时竖栏在左）。
/// 与 [isRightSystemStrip] 对称。
bool isLeftSystemStrip(EdgeInsets viewPadding) =>
    Platform.isIOS &&
    viewPadding.left >= _kDockMinInset &&
    viewPadding.right < 8;
