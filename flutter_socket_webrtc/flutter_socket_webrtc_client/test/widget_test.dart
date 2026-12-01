import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_socket_webrtc/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('renders Flutter Socket WebRTC home list', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    app.main();
    await tester.pumpAndSettle();

    expect(find.text('Flutter Socket WebRTC'), findsOneWidget);
    expect(find.text('Socket'), findsOneWidget);
    expect(find.text('TCP / UDP'), findsOneWidget);
  });
}
