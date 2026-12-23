import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nasaq/main.dart';

void main() {
  testWidgets('Production entry shows phone sign-in without the sample shortcut',
      (tester) async {
    expect(const bool.fromEnvironment('DEMO', defaultValue: true), isFalse);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    app.prefs = await SharedPreferences.getInstance();
    app.demo = false;
    app.token = '';
    app.spaces = [];

    await tester.pumpWidget(const Nasaq());
    await tester.pumpAndSettle();

    expect(find.text('أهلًا بك في نسق'), findsOneWidget);
    expect(find.text('إرسال رمز التحقق'), findsOneWidget);
    expect(find.text('استكشف النسخة التجريبية'), findsNothing);
  });
}
