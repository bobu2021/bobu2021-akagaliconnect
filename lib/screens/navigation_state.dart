import 'package:flutter/foundation.dart';

// Shared bottom-tab index for HomeScreen so child pages can switch tabs
// without creating separate navigation stacks.
final ValueNotifier<int> homeTabIndex = ValueNotifier<int>(0);
