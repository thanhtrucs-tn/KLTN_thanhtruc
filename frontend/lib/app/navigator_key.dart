import 'package:flutter/material.dart';

/// Key điều hướng gốc — dùng để ApiClient.onUnauthorized quay về LoginScreen
/// khi JWT hết hạn (401) từ bất kỳ màn nào.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
