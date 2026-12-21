import 'package:flutter_test/flutter_test.dart';
import 'package:sentient_ai_app/main.dart';
import 'package:sentient_ai_app/services/dashboard_controller.dart';

void main() {
  testWidgets('SentientAiApp renders unified dashboard', (tester) async {
    final controller = DashboardController(autoStart: false);
    addTearDown(controller.dispose);

    await tester.pumpWidget(SentientAiApp(dashboardController: controller));

    expect(find.text('Sentient-AI × Cothink'), findsOneWidget);
    expect(find.text('Agent Dispatch'), findsOneWidget);
    expect(find.text('CBT Engine'), findsOneWidget);
    expect(find.text('Crypto Suite'), findsOneWidget);
    expect(find.text('Thermal Monitor'), findsOneWidget);
    expect(find.text('Task Manager'), findsOneWidget);
  });
}
