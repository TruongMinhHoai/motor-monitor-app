import 'package:flutter_test/flutter_test.dart';
import 'package:motor_monitor_app/main.dart';

void main() {
  testWidgets('App launches to ConnectScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const MotorMonitorApp());
    expect(find.text('Giám sát Động cơ'), findsOneWidget);
  });
}
