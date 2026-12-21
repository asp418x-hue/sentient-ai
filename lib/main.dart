import 'package:flutter/material.dart';
import 'screens/cbt_screen.dart';
import 'screens/config_screen.dart';
import 'screens/crypto_screen.dart';
import 'screens/dashboard.dart';
import 'screens/dispatch_screen.dart';
import 'screens/instruction_builder.dart';
import 'screens/task_manager_screen.dart';
import 'screens/thermal_screen.dart';
import 'services/dashboard_controller.dart';

void main() {
  runApp(const SentientAiApp());
}

class SentientAiApp extends StatelessWidget {
  final DashboardController? dashboardController;
  const SentientAiApp({super.key, this.dashboardController});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sentient-AI',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD32F2F),
          brightness: Brightness.dark,
          surface: const Color(0xFF141414),
        ),
        scaffoldBackgroundColor: const Color(0xFF0D0D0D),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          foregroundColor: Color(0xFFE0E0E0),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF1A1A1A),
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2A2A2A), width: 1),
          ),
        ),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => CoreDashboard(controller: dashboardController),
        '/dispatch': (context) => const DispatchScreen(),
        '/cbt': (context) => const CbtScreen(),
        '/crypto': (context) => const CryptoScreen(),
        '/thermal': (context) => const ThermalScreen(),
        '/tasks': (context) => const TaskManagerScreen(),
        '/instruction': (context) => const InstructionBuilderScreen(),
        '/config': (context) => const ConfigScreen(),
      },
    );
  }
}
