part of 'main.dart';

class Mark extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 40, s.height / 40);
    for (final k in [2, 1, 0]) {
      final y = 5.0 + k * 8;
      final path = Path()
        ..moveTo(3, y + 6)
        ..lineTo(18, y - 1)
        ..quadraticBezierTo(20, y - 2, 22, y - 1)
        ..lineTo(37, y + 6)
        ..quadraticBezierTo(39, y + 7, 37, y + 8)
        ..lineTo(22, y + 15)
        ..quadraticBezierTo(20, y + 16, 18, y + 15)
        ..lineTo(3, y + 8)
        ..quadraticBezierTo(1, y + 7, 3, y + 6)
        ..close();
      c.drawPath(
        path,
        Paint()..color = Color([0xff43d7b0, 0xff009876, 0xff005845][k]),
      );
    }
  }

  @override
  bool shouldRepaint(Mark old) => false;
}

Widget logo({double h = 38}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    CustomPaint(painter: Mark(), size: Size.square(h)),
    sp,
    tx(tr('نَسَق', 'Nasaq'), size: h * .74, weight: heavy),
  ],
);
void locale(bool value) {
  app.english = value;
  app.prefs.setBool('en', value);
  app.emit();
}

void darkMode(bool value) {
  app.dark = value;
  app.prefs.setBool('dark', value);
  app.emit();
}

Widget front(Widget content, {bool prefs = true}) => Scaffold(
  body: SafeArea(
    child: LayoutBuilder(
      builder: (ctx, b) => SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0, b.maxHeight - 44)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (prefs)
                Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      link(
                        tr('English', 'العربية'),
                        () => locale(!app.english),
                      ),
                      ib(
                        app.dark ? I.sun : I.moon,
                        tr('المظهر', 'Theme'),
                        () => darkMode(!app.dark),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 436),
                  child: vlist([
                    Center(child: logo(h: 50)),
                    const SizedBox(height: 34),
                    content,
                  ]),
                ),
              ),
              const SizedBox(height: 75),
            ],
          ),
        ),
      ),
    ),
  ),
);
String asciiPhone(String v) {
  var n = v.trim().replaceAll(RegExp(r'[\s()-]'), '');
  for (var i = 0; i < 10; i++) {
    n = n.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i').replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
  }
  return n;
}

bool validPhone(String v) => RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(v);

class Entry extends StatefulWidget {
  const Entry({super.key});
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  final phone = TextEditingController(text: '+20'),
      code = TextEditingController();
  bool otp = false;
  int remain = 0;
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final p = asciiPhone(phone.text).replaceFirst(RegExp(r'^\+200'), '+20');
    if (!validPhone(p)) {
      toast(
        tr(
          'اكتب رقم الهاتف مع رمز الدولة مثل ‎+20',
          'Include country code, e.g. +20',
        ),
      );
      return;
    }
    if (await app.call('otp', {'phone': p}) && mounted) {
      setState(() {
        otp = true;
        remain = 45;
        phone.text = p;
        code.clear();
      });
      timer?.cancel();
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => remain--);
        if (remain <= 0) t.cancel();
      });
    }
  }

  void verify() {
    final n = asciiPhone(code.text);
    if (n.length != 6) {
      toast(tr('اكتب الرمز من ٦ أرقام', 'Enter the six-digit code'));
      return;
    }
    app.call('verify', {'phone': phone.text, 'code': n});
  }

  @override
  Widget build(BuildContext context) => front(
    vlist([
      tx(
        otp
            ? tr('أدخل رمز التحقق', 'Check your phone')
            : tr('أهلًا بك في نسق', 'Welcome to Nasaq'),
        weight: heavy,
        size: 27,
        align: TextAlign.center,
      ),
      s8,
      tx(
        otp
            ? tr(
                'طلبنا إرسال رمز SMS إلى ‎${phone.text}',
                'We requested an SMS code for ${phone.text}',
              )
            : tr(
                'ادخل أو أنشئ حسابًا برمز يصلك في رسالة SMS',
                'Sign in or register using a code sent by SMS',
              ),
        align: TextAlign.center,
        color: muted,
      ),
      const SizedBox(height: 28),
      if (!otp) ...[
        tx(tr('رقم الهاتف مع مفتاح الدولة', 'Phone with country code')),
        s8,
        input(
          '+20 1XX XXX XXXX',
          controller: phone,
          type: TextInputType.phone,
          icon: I.phone,
          dir: TextDirection.ltr,
          submit: (_) => send(),
        ),
        gap,
        btn(
          app.working
              ? tr('جارٍ الإرسال…', 'Sending…')
              : tr('إرسال رمز التحقق', 'Send verification code'),
          app.working ? null : send,
          primary: true,
          full: true,
        ),
        if (const bool.fromEnvironment('DEMO', defaultValue: true)) ...[
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: sub(tr('أو', 'or')),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 22),
          btn(
            tr('استكشف النسخة التجريبية', 'Explore the demo'),
            app.working ? null : app.enterDemo,
            icon: I.layoutDashboard,
            full: true,
          ),
          gap,
          sub(
            tr(
              'بيانات توضيحية على جهازك فقط. لن يُرسل أي محتوى لحسابات حقيقية.',
              'Local sample data only. Nothing will be sent to real accounts.',
            ),
          ),
        ],
      ] else ...[
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLength: 6,
          autofocus: true,
          style: TextStyle(
            letterSpacing: 11,
            fontSize: 24,
            fontWeight: bold,
            color: ink,
          ),
          decoration: const InputDecoration(
            hintText: '• • • • • •',
            counterText: '',
          ),
          onSubmitted: (_) => verify(),
        ),
        gap,
        btn(
          tr('تحقق ومتابعة', 'Verify and continue'),
          app.working ? null : verify,
          primary: true,
          full: true,
        ),
        gap,
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            link(
              tr('تغيير الرقم', 'Change number'),
              () => setState(() => otp = false),
            ),
            link(
              remain > 0
                  ? tr('إعادة الإرسال بعد $remain ث', 'Resend in $remain s')
                  : tr('إعادة الإرسال', 'Resend code'),
              remain > 0 || app.working ? null : send,
              color: remain > 0 ? muted : brand,
            ),
          ],
        ),
      ],
    ]),
  );
}

class LockPage extends StatelessWidget {
  const LockPage({super.key});
  @override
  Widget build(BuildContext context) => front(
    vlist([
      Icon(I.lockKeyhole, size: 36, color: brand),
      gap,
      tx(
        tr('مساحتك مقفلة', 'Workspace locked'),
        size: 22,
        weight: bold,
        align: TextAlign.center,
      ),
      gap,
      btn(
        tr('فتح بقفل الجهاز', 'Unlock with device'),
        () async {
          if (await app.authenticate()) {
            app.locked = false;
            app.emit();
            app.sync();
          }
        },
        icon: I.fingerprint,
        full: true,
        primary: true,
      ),
      gap,
      Center(
        child: link(tr('العودة لتسجيل الدخول', 'Return to sign in'), signOut),
      ),
    ]),
    prefs: false,
  );
}

class Setup extends StatefulWidget {
  const Setup({super.key});
  @override
  State<Setup> createState() => _SetupState();
}

class _SetupState extends State<Setup> {
  String value = '';
  @override
  Widget build(BuildContext context) {
    final first = app.name.isEmpty;
    return front(
      vlist([
        tx(
          first
              ? tr('عرّفنا بنفسك', 'Your profile')
              : tr('مساحة العمل', 'Workspace'),
          weight: heavy,
          size: 25,
        ),
        if (!first) ...inviteTiles(),
        gap,
        KeyedSubtree(
          key: ValueKey(first),
          child: input(
            first
                ? tr('الاسم الكامل', 'Full name')
                : tr('اسم الشركة', 'Company name'),
            limit: 80,
            change: (n) => value = n,
          ),
        ),
        gap,
        btn(
          first
              ? tr('متابعة', 'Continue')
              : tr('إنشاء مساحة عمل', 'Create workspace'),
          app.working
              ? null
              : () async {
                  if (value.trim().isEmpty) {
                    toast(tr('أدخل الاسم أولًا', 'Enter a name'));
                    return;
                  }
                  if (await app.call(first ? 'profile' : 'create', {
                    'name': value.trim(),
                  })) {
                    value = '';
                  }
                },
          primary: true,
          full: true,
        ),
        gap,
        Center(child: link(tr('تسجيل الخروج', 'Sign out'), signOut)),
      ]),
    );
  }
}
