import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'features/sos_simulator/presentation/screens/home_screen.dart';

void main() {
  // Mở kênh để foreground service (isolate nền) gửi kết quả SOS về màn hình.
  FlutterForegroundTask.initCommunicationPort();
  runApp(const ProviderScope(child: SosDeviceSimulatorApp()));
}

/// Root widget of the SOS Device Simulator application.
class SosDeviceSimulatorApp extends StatelessWidget {
  const SosDeviceSimulatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.red,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.red,
          brightness: Brightness.dark,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
