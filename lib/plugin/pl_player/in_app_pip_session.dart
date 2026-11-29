import 'package:flutter/foundation.dart';

/// Tracks which playback session the app-wide overlay should render.
final class InAppPipSession<T extends Object> extends ValueNotifier<T?> {
  InAppPipSession() : super(null);

  void show(T session) => value = session;

  bool reclaim(T session) {
    if (!identical(value, session)) return false;
    value = null;
    return true;
  }

  bool takeOver(T session, {required bool playing, required bool buffering}) {
    if (!playing || buffering) return false;
    if (!identical(value, session)) value = null;
    return true;
  }
}
