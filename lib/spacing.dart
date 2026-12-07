import 'package:flutter/material.dart';

/// The one spacing scale the app uses.
///
/// Cards and screens breathe with 16, sections are separated by 20. Nothing in
/// a screen should introduce 12, 14 or 22 of its own — the inconsistencies
/// those caused were the reason for this file.
class AppSpace {
  /// Inside a card.
  static const double card = 16;

  /// Between sections, and the screen's side margin.
  static const double section = 20;

  /// Between tightly related items inside a card.
  static const double tight = 8;

  static const EdgeInsets cardPadding = EdgeInsets.all(card);
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: section);

  /// Full-width block inside a screen.
  static const EdgeInsets block =
      EdgeInsets.symmetric(horizontal: section, vertical: 0);
}

/// Minimum height of anything that can be tapped.
const double kTouchTarget = 48;
