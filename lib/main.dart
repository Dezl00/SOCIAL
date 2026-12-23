import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart' as intl;
import 'package:local_auth/local_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'models.dart';
part 'kit.dart';
part 'entry.dart';
part 'shell.dart';
part 'dashboard.dart';
part 'publishing.dart';
part 'composer.dart';
part 'inbox.dart';
part 'settings.dart';
part 'accounts.dart';

final app = Store();
final nav = GlobalKey<NavigatorState>();
final messenger = GlobalKey<ScaffoldMessengerState>();
String tr(String ar, String en) => app.english ? en : ar;
String translated(RowData data, String key) =>
    app.english && data['en'] != null ? data['en'] : data[key] ?? '';
String dateLabel(String iso, [String format = 'd MMM، h:mm a']) =>
    intl.DateFormat(
      app.english ? format.replaceAll('،', ',') : format,
      tr('ar', 'en'),
    ).format(DateTime.parse(iso).toLocal());
bool get phoneOS =>
    !kIsWeb &&
    [
      TargetPlatform.iOS,
      TargetPlatform.android,
    ].contains(defaultTargetPlatform);
void toast(String msg) {
  final m = messenger.currentState;
  m?.clearSnackBars();
  m?.showSnackBar(
    SnackBar(
      elevation: 0,
      duration: const Duration(seconds: 4),
      content: Text(
        msg,
        style: TextStyle(color: paper, fontFamily: 'Plex'),
      ),
      backgroundColor: ink,
    ),
  );
}

class Store extends ChangeNotifier {
  late SharedPreferences prefs;
  final vault = const FlutterSecureStorage();
  bool english = false,
      dark = false,
      demo = false,
      locked = false,
      quick = false,
      manualOffline = false,
      down = false,
      working = false,
      slow = false,
      conflict = false;
  String phone = '', name = '', token = '', current = '', pendingId = '';
  int page = 0;
  bool get offline => manualOffline || down;
  bool get signed => demo || token.isNotEmpty;
  List<RowData> spaces = [], invites = [];
  RowData get w =>
      spaces.firstWhere((s) => s['id'] == current, orElse: () => spaces.first);
  List<RowData> list(String k) => rows(w[k]);
  bool can(String op) => allowed(w['role'], op);
  RowData account(String id) => list('accounts').firstWhere(
    (e) => e['id'] == id,
    orElse: () => {
      'id': id,
      'type': id,
      'name': tr('غير مرتبط', 'Disconnected'),
      'active': false,
    },
  );
  List<RowData> get posts => list('posts');
  List<RowData> get chats => list('chats');
  int get unread => chats.where((c) => c['unread'] == true).length;
  void emit() => notifyListeners();
  void go(int n) {
    page = n;
    emit();
  }

  void select(String id) {
    current = id;
    page = 0;
    persist();
    emit();
  }

  Future<void> start() async {
    prefs = await SharedPreferences.getInstance();
    english = prefs.getBool('en') ?? false;
    dark = prefs.getBool('dark') ?? false;
    quick = phoneOS && (prefs.getBool('quick') ?? false);
    try {
      final session = await vault.read(key: 'session');
      if (session != null) {
        final s = jsonDecode(session);
        token = s['token'];
        phone = s['phone'];
        name = s['name'];
        spaces = rows(s['spaces']);
        invites = rows(s['invites']);
        current = s['current'];
        pendingId = s['pending'] ?? '';
        locked = quick;
      }
    } catch (_) {
      token = '';
    }
    if (!signed &&
        const bool.fromEnvironment('DEMO', defaultValue: true) &&
        (Uri.base.queryParameters['demo'] == '1' ||
            prefs.getBool('demo') == true)) {
      enterDemo();
      locked = quick;
    }
  }

  void listen() {
    void network(List<ConnectivityResult> r) {
      final before = down;
      down = r.contains(ConnectivityResult.none);
      if (!offline && before) sync();
      emit();
    }

    Connectivity().onConnectivityChanged.listen(network, onError: (_) {});
    Connectivity().checkConnectivity().then(network).catchError((_) {});
    Timer.periodic(const Duration(seconds: 30), (_) {
      if (demo &&
          !offline &&
          !locked &&
          spaces.any(
            (s) =>
                pendingCount(s) > 0 ||
                rows(s['posts']).any(
                  (p) =>
                      statusOf(p) == 'scheduled' &&
                      !DateTime.parse(p['date']).isAfter(DateTime.now()),
                ),
          ))
        sync();
    });
    if (signed && !locked) {
      if (kIsWeb && !demo && Uri.base.queryParameters['meta'] == 'connected') {
        page = 6;
        emit();
        sync().then((_) {
          toast(
            tr('تم ربط الحساب بنجاح', 'Account connected successfully'),
          );
        });
      } else {
        sync();
      }
    }
  }

  void enterDemo() {
    demo = true;
    current = prefs.getString('demoId') ?? '';
    name = prefs.getString('demoName') ?? 'عمر عادل';
    phone = '+201000000000';
    spaces = rows(jsonDecode(prefs.getString('sample') ?? '[]'));
    if (spaces.isEmpty) spaces = demoSpaces().map(clone).toList();
    if (!spaces.any((e) => e['id'] == current)) current = spaces.first['id'];
    prefs.setBool('demo', true);
    persist();
    emit();
  }

  Future<void> persist() async {
    if (demo) {
      final snapshot = jsonEncode(spaces);
      final display = name;
      await prefs.setString('demoId', current);
      await prefs.setString('demoName', display);
      await prefs.setString('sample', snapshot);
    } else if (signed) {
      await vault.write(
        key: 'session',
        value: jsonEncode({
          'phone': phone,
          'token': token,
          'spaces': spaces,
          'invites': invites,
          'current': current,
          'name': name,
          'pending': pendingId,
        }),
      );
    }
  }

  void changed() {
    emit();
    persist().catchError((_) {
      toast(tr('تعذّر حفظ النسخة المحلية', 'Could not save local data'));
    });
  }

  Future<RowData> request(String route, RowData body) async {
    const base = String.fromEnvironment('API_URL');
    if (base.isEmpty && !kIsWeb) throw 'provider';
    final uri = Uri.parse(
      base.isEmpty ? '${Uri.base.origin}/api/$route' : '$base/api/$route',
    );
    final r = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 13));
    final val = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200) throw val['error'];
    return val;
  }

  void accept(RowData d) {
    token = d['token'] ?? token;
    spaces = rows(d['spaces']);
    invites = rows(d['invites']);
    name = d['name'];
    current = d['selected'] ?? current;
    if (spaces.isNotEmpty && !spaces.any((e) => e['id'] == current)) {
      current = spaces.first['id'];
      page = 0;
    }
  }

  Future<bool> call(String route, [RowData body = const {}]) async {
    if (working) return false;
    if (offline) {
      toast(tr('يتطلب الإجراء اتصالًا بالإنترنت', 'Connect to continue'));
      return false;
    }
    if (pendingId.isNotEmpty && route != 'draft' && route != 'discard') {
      toast(tr('زامن مسوداتك أولًا', 'Sync your drafts first'));
      return false;
    }
    working = true;
    emit();
    final timer = Timer(const Duration(milliseconds: 420), () {
      slow = true;
      emit();
    });
    try {
      final d = await request(route == 'discard' ? 'state' : route, {
        if (spaces.isNotEmpty) 'id': w['id'],
        if (spaces.isNotEmpty) 'rev': w['rev'],
        ...body,
      });
      if (route != 'otp') {
        if (route == 'verify') phone = body['phone'];
        accept(d);
        pendingId = '';
        conflict = false;
        await persist();
        if (route == 'inbox_sync' &&
            d['warnings'] is List &&
            (d['warnings'] as List).isNotEmpty) {
          toast(
            tr(
              'تعذّر تحديث بعض الرسائل أو التعليقات. تحقق من صلاحيات الصفحة.',
              'Some messages or comments could not sync. Check Page permissions.',
            ),
          );
        }
      }
      return true;
    } catch (e) {
      if (e == 'expired') {
        await logout(remote: false);
      }
      if ((e == 'conflict' || e == 'denied') && pendingId.isNotEmpty)
        conflict = true;
      toast(switch (e) {
        'provider' => tr(
          'خدمة الرسائل لم تُضبط بعد. تقدر تستكشف النسخة التجريبية.',
          'SMS is not configured. You can explore the demo.',
        ),
        'sms_failed' => tr(
          'تعذّر تأكيد إرسال الرسالة. انتظر قليلًا ثم أعد المحاولة.',
          'SMS could not be confirmed. Wait a moment and try again.',
        ),
        'otp' => tr(
          'الرمز غير صحيح أو انتهت صلاحيته',
          'Invalid or expired code',
        ),
        'rate' => tr(
          'انتظر قليلًا قبل المحاولة مجددًا',
          'Please wait before trying again',
        ),
        'duplicate' => tr(
          'هذا الرقم مضاف بالفعل',
          'This number is already included',
        ),
        'expired' => tr(
          'انتهت الجلسة. سجّل الدخول مجددًا',
          'Session expired. Sign in again',
        ),
        'conflict' => tr(
          'تغيّرت بيانات الشركة. راجع المزامنة في الإعدادات.',
          'Workspace changed. Check sync in settings.',
        ),
        'denied' => tr('ليست لديك صلاحية', 'Permission denied'),
        'publish_failed' => tr(
          'تعذّر النشر على المنصة. تأكد من صلاحيات الصفحة ثم أعد المحاولة.',
          'Could not publish to the platform. Check page permissions and try again.',
        ),
        'schedule_too_soon' => tr(
          'اختر موعدًا بعد 10 دقائق على الأقل',
          'Select a time at least 10 minutes from now',
        ),
        'sync_failed' => tr(
          'تعذّر تحديث الوارد من فيسبوك. تحقق من صلاحيات الصفحة أو أعد ربط الحساب.',
          'Could not sync inbox from Facebook. Check Page permissions or reconnect.',
        ),
        'invalid' => tr('راجع البيانات المدخلة', 'Check your input'),
        _ => tr('تعذّر الاتصال بالخادم', 'Could not reach the server'),
      });
      return false;
    } finally {
      timer.cancel();
      working = false;
      slow = false;
      emit();
    }
  }

  Future<void> draftsChanged() async {
    if (!demo) {
      pendingId = w['id'];
    }
    changed();
    if (!demo && !offline) await sync();
  }

  Future<void> sync() async {
    if (offline || !signed || working || locked) return;
    if (demo) {
      for (final s in spaces) {
        tick(s, DateTime.now());
      }
      changed();
      return;
    }
    if (pendingId.isEmpty) {
      await call('state');
      return;
    }
    final s = spaces.firstWhere((e) => e['id'] == pendingId);
    await call('draft', {
      'id': pendingId,
      'rev': s['rev'],
      'posts': s['posts'],
      'media': s['media'],
    });
  }

  Future<bool> authenticate() async {
    if (!phoneOS) return false;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: tr('تأكيد الهوية لفتح نسق', 'Verify to open Nasaq'),
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      toast(
        tr(
          'فعّل قفل الشاشة أو البصمة من إعدادات الجهاز',
          'Set up a device passcode or biometrics first',
        ),
      );
      return false;
    }
  }

  Future<void> logout({bool remote = true}) async {
    if (remote && !demo && signed) {
      try {
        await request('logout', {});
      } catch (_) {}
    }
    await prefs.setBool('demo', false);
    await prefs.setBool('quick', false);
    try {
      await vault.delete(key: 'session');
    } catch (_) {}
    quick = locked = demo = manualOffline = conflict = false;
    page = 0;
    current = phone = token = name = pendingId = '';
    spaces = [];
    invites = [];
    nav.currentState?.popUntil((r) => r.isFirst);
    emit();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.start();
  runApp(const Nasaq());
  app.listen();
}

class Nasaq extends StatefulWidget {
  const Nasaq({super.key});
  @override
  State<Nasaq> createState() => _NasaqState();
}

class _NasaqState extends State<Nasaq> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime? paused;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) paused = DateTime.now();
    if (state == AppLifecycleState.resumed && paused != null) {
      if (app.quick &&
          app.signed &&
          DateTime.now().difference(paused!).inSeconds > 30) {
        app.locked = true;
        nav.currentState?.popUntil((r) => r.isFirst);
        app.emit();
      }
      paused = null;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => MaterialApp(
      navigatorKey: nav,
      scaffoldMessengerKey: messenger,
      debugShowCheckedModeBanner: false,
      title: 'Nasaq • نسق',
      locale: Locale(tr('ar', 'en')),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(),
      themeAnimationDuration: Duration.zero,
      home: app.locked
          ? const LockPage()
          : !app.signed
          ? Entry()
          : app.name.isEmpty || app.spaces.isEmpty
          ? Setup()
          : Shell(key: ValueKey(app.w['id'])),
    ),
  );
}
