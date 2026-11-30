import 'package:flutter/material.dart';
import 'screens/connect_screen.dart';
import 'screens/dashboard_screen.dart';
import 'services/motor_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MotorMonitorApp());
}

class MotorMonitorApp extends StatefulWidget {
  const MotorMonitorApp({super.key});

  @override
  State<MotorMonitorApp> createState() => _MotorMonitorAppState();
}

class _MotorMonitorAppState extends State<MotorMonitorApp> {
  final MotorMonitorController _controller = MotorMonitorController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final lightTheme = ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF1D4ED8),
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        );
        final darkTheme = ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF3B82F6),
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0F172A),
        );

        final showDashboard =
            _controller.status == ConnectionStatus.connected ||
                _controller.status == ConnectionStatus.reconnecting ||
                _controller.status == ConnectionStatus.demo;

        return MaterialApp(
          title: 'Giám sát Động cơ — ESP32',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: _controller.darkTheme ? ThemeMode.dark : ThemeMode.light,
          home: showDashboard
              ? DashboardScreen(controller: _controller)
              : ConnectScreen(controller: _controller),
        );
      },
    );
  }
}
