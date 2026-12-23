import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nasaq/main.dart';
import 'package:nasaq/models.dart';
import 'package:flutter/services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final entry in {
      'Plex': [
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
        'assets/fonts/IBMPlexSansArabic-Bold.ttf',
      ],
      'packages/lucide_icons_flutter/Lucide': [
        'packages/lucide_icons_flutter/assets/lucide.ttf',
      ],
      'packages/font_awesome_flutter/FontAwesomeBrands': [
        'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Brands-Regular-400.otf',
      ],
      'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final f in entry.value) {
        loader.addFont(rootBundle.load(f));
      }
      await loader.load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    app.prefs = await SharedPreferences.getInstance();
    app.page = 0;
    app.english = false;
    app.dark = false;
    app.demo = false;
    app.manualOffline = false;
    app.spaces = [];
    app.token = '';
    app.name = '';
    app.current = '';
  });
  test('Different roles cannot cross permission boundaries', () {
    expect(allowed('viewer', 'reply'), false);
    expect(allowed('support', 'reply'), true);
    expect(allowed('editor', 'publish'), false);
    expect(allowed('editor', 'write'), true);
    expect(allowed('admin', 'team'), true);
    expect(allowed('reviewer', 'publish'), true);
  });
  test(
    'Each network succeeds independently and deleted copies stay deleted',
    () {
      final w = clone(demoSpaces().first);
      final p = rows(w['posts']).first;
      p['dest'] = {
        'instagram': 'deleted',
        'facebook': 'queued',
        'x': 'scheduled',
      };
      rows(w['accounts']).last['active'] = false;
      tick(w, DateTime.now());
      expect(p['dest'], {
        'instagram': 'deleted',
        'facebook': 'live',
        'x': 'failed',
      });
      expect(statusOf(p), 'failed');
      expect(pendingCount(w), 0);
    },
  );
  testWidgets(
    'Sign in, explore, and render every workspace section in both directions',
    (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = 1;
      for (final size in [
        const Size(390, 844),
        const Size(1440, 1000),
        const Size(320, 690),
        const Size(820, 1080),
      ]) {
        t.view.physicalSize = size;
        if (!app.demo) {
          await t.pumpWidget(RepaintBoundary(key: key, child: const Nasaq()));
          await t.pumpAndSettle();
          expect(find.text('إرسال رمز التحقق'), findsOneWidget);
          await t.tap(find.text('استكشف النسخة التجريبية'));
          await t.pumpAndSettle();
        }
        for (final lang in [false, true]) {
          locale(lang);
          darkMode(lang);
          for (int p = 0; p < 10; p++) {
            app.go(p);
            await t.pumpAndSettle();
            expect(
              find.text(p == 0 ? tr('نظرة عامة', 'Overview') : sections[p]),
              findsWidgets,
            );
            if (const bool.fromEnvironment('CAPTURE') &&
                [0, 1, 2, 3, 5, 6, 7, 8].contains(p) &&
                (!lang || p == 0) &&
                (size.width == 1440 || size.width == 390)) {
              await t.pumpAndSettle();
              await t.runAsync(() async {
                await Future<void>.delayed(const Duration(milliseconds: 300));
              });
              await t.pumpAndSettle();
              await capture(
                key,
                '${p == 0 ? 'overview' : 'screen-$p'}-${size.width.toInt()}-${lang ? 'en' : 'ar'}',
              );
            }
            expect(
              t.takeException(),
              isNull,
              reason: 'page $p $size english=$lang',
            );
          }
        }
      }
    },
  );
  testWidgets('Compose, queue offline, sync, open inbox and reply', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    app.enterDemo();
    app.manualOffline = true;
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: const Nasaq()));
    await t.pumpAndSettle();
    compose(asset: '0');
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'اختبار');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('نشر الآن'));
    await t.pumpAndSettle();
    await t.tap(find.text('نشر الآن'));
    await t.pumpAndSettle();
    expect(statusOf(app.posts.first), 'queued');
    app.manualOffline = false;
    await app.sync();
    await t.pumpAndSettle();
    expect(statusOf(app.posts.first), 'live');
    app.go(3);
    await t.pumpAndSettle();
    expect(
      find.byType(Inbox),
      findsOneWidget,
      reason: t
          .widgetList<Text>(find.byType(Text))
          .map((e) => e.data)
          .join(' '),
    );
    await t.tap(find.text('سارة أحمد'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).last, 'أهلًا');
    await t.tap(find.text('إرسال الرد'));
    await t.pumpAndSettle();
    expect(rows(app.chats.first['messages']).last['body'], 'أهلًا');
  });
  testWidgets(
    'Workspace switching, team invitation, platform steps and post detail',
    (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = 1;
      for (final width in [390, 1440]) {
        t.view.physicalSize = Size(width.toDouble(), width == 390 ? 844 : 1000);
        Future<void> snap(String name) async {
          await t.pumpAndSettle();
          if (const bool.fromEnvironment('CAPTURE')) {
            await t.runAsync(
              () async =>
                  Future<void>.delayed(const Duration(milliseconds: 200)),
            );
            await t.pumpAndSettle();
            await capture(key, '$name-$width-ar');
          }
        }

        await t.pumpWidget(RepaintBoundary(key: key, child: const Nasaq()));
        await t.pumpAndSettle();
        if (!app.demo) {
          await snap('sign-in');
          app.enterDemo();
          await t.pumpAndSettle();
        }
        final a = app.w['id'];
        app.select(app.spaces.last['id']);
        await t.pumpAndSettle();
        expect(app.posts, isEmpty);
        app.select(a);
        await t.pumpAndSettle();
        app.go(6);
        await t.pumpAndSettle();
        wizard('instagram');
        await snap('connect');
        for (int i = 0; i < 3; i++) {
          await t.tap(find.text('التالي'));
          await t.pumpAndSettle();
        }
        expect(find.text('ربط تجريبي'), findsOneWidget);
        await t.tap(find.text('ربط تجريبي'));
        await t.pumpAndSettle();
        expect(app.list('accounts').length, width == 390 ? 4 : 5);
        app.go(7);
        await t.pumpAndSettle();
        memberEditor();
        await snap('invite');
        await t.enterText(find.byType(TextFormField), '+2010000$width');
        await t.tap(find.text('إضافة الدعوة'));
        await t.pumpAndSettle();
        expect(app.list('members').last['pending'], isTrue);
        app.go(1);
        await t.pumpAndSettle();
        postDetails(app.posts.first);
        await snap('details');
        nav.currentState!.pop();
        await t.pumpAndSettle();
        compose(original: app.posts[1]);
        await snap('editor');
        nav.currentState!.pop();
        await t.pumpAndSettle();
        app.go(3);
        await t.pumpAndSettle();
        conversation(app.chats.first);
        await snap('conversation');
        nav.currentState!.pop();
        await t.pumpAndSettle();
        app.go(9);
        await snap('alerts');
        app.go(4);
        await snap('report');
        expect(t.takeException(), isNull);
        await app.logout();
        await t.pumpAndSettle();
      }
    },
  );
}

Future<void> capture(GlobalKey key, String name) async {
  final tester = TestWidgetsFlutterBinding.instance;
  await tester.runAsync(() async {
    final node =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await node.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File('docs/screens/$name.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
