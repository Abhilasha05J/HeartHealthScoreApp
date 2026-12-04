import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Soft card shadow from the workout mockup. Apply on the OUTER decoration —
/// a ClipRRect around the card would clip it away.
const workoutCardShadow = [
  BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6)),
];

/// 5234 -> "5,234"
String formatCount(int v) => NumberFormat.decimalPattern().format(v);