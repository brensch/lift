import 'package:flutter/widgets.dart';

/// Whether the phone is asked for less motion: Android's setting, or an
/// iPhone's, which is its own.
bool lessMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.reduceMotionOf(context);
