import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nasaq/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Arabic and Persian digits normalize and multi-recipient input fails',
    () {
      expect(asciiPhone(' (+٢٠) ١٥٥٥-۰۱۰۱۰۱ '), '+201555010101');
      expect(validPhone(asciiPhone('+٢٠ ١٥٥٥ ٠١٠١٠١')), isTrue);
      expect(validPhone('+201555010101,+201555010102'), isFalse);
    },
  );

  // No real server. Pass --dart-define=API_URL=https://nasaq.invalid for this test.
  if (const String.fromEnvironment('API_URL') != 'https://nasaq.invalid')
    return;

  testWidgets('SMS failure, retry, code verification and sign-in in Arabic', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    app.prefs = await SharedPreferences.getInstance();
    app.english = false;
    app.demo = false;
    app.token = '';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final requests = <http.Request>[];
    await http.runWithClient(
      () async {
        await t.pumpWidget(const Nasaq());
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '+٢٠ ٠١٥٥٥ ٠١٠١٠١');
        final send = find.text('إرسال رمز التحقق');
        await t.tap(send);
        await t.pumpAndSettle();
        expect(requests, hasLength(1));
        expect(requests.first.url.path, '/api/otp');
        expect(jsonDecode(requests.first.body), {'phone': '+201555010101'});
        expect(
          find.textContaining('تعذّر تأكيد إرسال الرسالة'),
          findsOneWidget,
        );
        expect(find.text('أدخل رمز التحقق'), findsNothing);
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        await t.tap(send);
        await t.pumpAndSettle();
        expect(find.text('أدخل رمز التحقق'), findsOneWidget);
        expect(find.textContaining('إعادة الإرسال بعد'), findsOneWidget);
        await t.enterText(find.byType(TextField), '١٢٣٤٥٦');
        await t.tap(find.text('تحقق ومتابعة'));
        await t.pumpAndSettle();
        expect(requests, hasLength(3));
        expect(requests.last.url.path, '/api/verify');
        expect(jsonDecode(requests.last.body), {
          'phone': '+201555010101',
          'code': '123456',
        });
        expect(app.signed, isTrue);
        expect(app.phone, '+201555010101');
        expect(find.byType(Setup), findsOneWidget);
      },
      () => MockClient((req) async {
        requests.add(req);
        if (requests.length == 1)
          return http.Response('{"error":"sms_failed"}', 503);
        if (requests.length == 2) return http.Response('{"ok":true}', 200);
        return http.Response(
          '{"token":"fixture","name":"","spaces":[],"invites":[]}',
          200,
        );
      }),
    );
  });
}
