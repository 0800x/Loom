import 'package:flutter/foundation.dart';

/// A runtime gate shared by every development-only route and entry point.
/// Only debug builds expose the Design Lab; profile and release builds never
/// show it. (`kDebugMode` is false in profile and release.)
const bool loomDevelopmentSurfacesEnabled = kDebugMode;
