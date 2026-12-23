part of 'main.dart';

Widget accountsPage() => vlist([
  hint(
    app.demo
        ? tr(
            'الحسابات تجريبية. الربط هنا لا يطلب أي كلمة مرور.',
            'Demo accounts. This walkthrough never asks for a password.',
          )
        : tr(
            'اختر ربط الآن لفتح المنصة واختيار حساب شركتك.',
            'Choose Connect now to open the platform and select your business account.',
          ),
  ),
  gap,
  if (app.list('accounts').isNotEmpty) ...[
    box(
      separated(
        app
            .list('accounts')
            .map(
              (a) => tile(
                I.link,
                a['name'],
                app.can('accounts') ? () => manageAccount(a) : null,
                start: social(a['type'], size: 25),
                desc: platformName(a['type']),
                end: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    band(
                      a['active']
                          ? tr('متصل', 'Connected')
                          : tr('مفصول', 'Disconnected'),
                      a['active'] ? brand : red,
                    ),
                    if (app.can('accounts'))
                      ib(
                        I.ellipsis,
                        tr('إدارة', 'Manage'),
                        () => manageAccount(a),
                      ),
                  ],
                ),
              ),
            ),
      ),
    ),
    const SizedBox(height: 28),
  ],
  titleRow(tr('ربط حساب جديد', 'Connect another account')),
  gap,
  for (final p in platforms) ...[
    box(
      tile(
        I.link,
        platformName(p),
        () => !app.demo && p != 'x' ? connectMeta(p) : wizard(p),
        start: social(p, size: 26),
        desc: switch (p) {
          'instagram' => tr(
            'حساب أعمال أو منشئ محتوى',
            'Business or Creator account',
          ),
          'facebook' => tr('صفحة تملك صلاحية إدارتها', 'A Page you manage'),
          _ => tr(
            'حساب X مع تفويض المستخدم',
            'X account with user authorization',
          ),
        },
        end: ib(
          I.arrowUpRight,
          !app.demo && p != 'x'
              ? tr('ربط الآن', 'Connect now')
              : tr('خطوات الربط', 'Connection steps'),
          () => !app.demo && p != 'x' ? connectMeta(p) : wizard(p),
          c: brand,
        ),
      ),
      pad: 12,
    ),
    s8,
  ],
]);

Future<void> connectMeta(String platform) async {
  if (app.demo) {
    toast(
      tr(
        'الربط الحقيقي يحتاج تسجيل الدخول بحسابك.',
        'Sign in to connect a real account.',
      ),
    );
    return;
  }
  if (!app.can('accounts')) {
    toast(tr('ليست لديك صلاحية ربط الحسابات.', 'You cannot connect accounts.'));
    return;
  }
  if (app.offline) {
    toast(
      tr('اتصل بالإنترنت لبدء الربط.', 'Connect to the internet to continue.'),
    );
    return;
  }
  if (app.working) return;
  try {
    final result = await app.request('meta_start', {
      'id': app.w['id'],
      'rev': app.w['rev'],
      'platform': platform,
    });
    final uri = Uri.tryParse(result['authorizationUrl'] ?? '');
    if (uri == null ||
        !await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_self',
        )) {
      toast(
        tr(
          'تعذّر فتح صفحة تسجيل الدخول إلى Meta.',
          'Could not open Meta sign in.',
        ),
      );
    }
  } catch (error) {
    final code = error.toString();
    if (code == 'expired') {
      await app.logout(remote: false);
    }
    toast(switch (code) {
      'meta_config' => tr(
        'إعدادات Meta غير مكتملة على الخادم.',
        'Meta server settings are incomplete.',
      ),
      'conflict' => tr(
        'تغيّرت بيانات الشركة. أعد المحاولة.',
        'Workspace changed. Try again.',
      ),
      'expired' => tr(
        'انتهت الجلسة. سجّل الدخول مجددًا.',
        'Session expired. Sign in again.',
      ),
      'rate' => tr(
        'انتظر قليلًا قبل بدء محاولة ربط أخرى.',
        'Wait before starting another connection.',
      ),
      'denied' => tr(
        'تحتاج صلاحية مدير لربط الحسابات.',
        'Admin access is required to connect accounts.',
      ),
      _ => tr(
        'تعذّر بدء الربط. تأكد أن الخادم المحلي يعمل.',
        'Could not start the connection. Check the local server.',
      ),
    });
  }
}

void manageAccount(RowData a) {
  panel(
    platformName(a['type']),
    (ctx, _) => vlist([
      tile(I.link, a['name'], null, start: social(a['id'], size: 26)),
      hint(
        tr(
          'كل حساب له حالة نشر وصلاحيات مستقلة.',
          'Every account has independent permissions and delivery status.',
        ),
      ),
      gap,
      if (a['active'])
        btn(tr('فصل الحساب', 'Disconnect'), () async {
          if (await confirm(
            tr('فصل الحساب؟', 'Disconnect account?'),
            tr(
              'لن تُحذف المنشورات السابقة. سيتوقف النشر على هذه الوجهة.',
              'Existing posts stay intact. New deliveries will stop.',
            ),
          )) {
            if (app.demo) {
              a['active'] = false;
              app.changed();
              if (ctx.mounted) closePanel(ctx);
            } else {
              final ok = await app.call('disconnect', {'accountId': a['id']});
              if (ok && ctx.mounted) closePanel(ctx);
            }
          }
        }, danger: true)
      else
        btn(tr('إعادة الربط', 'Reconnect'), () {
          closePanel(ctx);
          if (!app.demo && (a['type'] == 'facebook' || a['type'] == 'instagram')) {
            unawaited(connectMeta(a['type']));
          } else {
            wizard(a['type'], existing: a);
          }
        }, primary: true),
    ]),
  );
}

void wizard(String p, {RowData? existing}) {
  int step = 0;
  String handle =
      existing?['name'] ?? '@demo.${app.list('accounts').length + 1}';
  final titles = [
    tr('تجهيز الحساب', 'Prepare your account'),
    tr('مراجعة الأذونات', 'Review access'),
    tr('اختيار الحساب', 'Choose an account'),
    tr('مراجعة الربط', 'Confirm connection'),
  ];
  final details = <String, List<String>>{
    'instagram': [
      tr(
        'استخدم حساب أعمال أو منشئ محتوى. يمكنك ربطه مباشرة من Instagram أو عبر صفحة فيسبوك.',
        'Use a Business or Creator account. Connect directly with Instagram or through a Facebook Page.',
      ),
      tr(
        'قراءة الملف الشخصي ونشر الصور والوصول للتعليقات والمحادثات المسموح بها.',
        'Profile, publishing, comments and eligible conversations.',
      ),
      tr(
        'اختيار حساب الأعمال بعد تفويض Instagram أو Meta.',
        'Select a professional profile after Instagram or Meta authorization.',
      ),
      tr(
        'تعديل النص بعد النشر غير مضمون. الحذف يتوقف على الربط والأذونات.',
        'Editing published captions is restricted. Deletion depends on login type and permissions.',
      ),
    ],
    'facebook': [
      tr(
        'سجّل الدخول بحساب يدير صفحة الشركة، وليس ملفًا للنشر الشخصي.',
        'Use an account that manages a company Page.',
      ),
      tr(
        'عرض الصفحات وإدارة منشورات الصفحة والتعليقات ورسائل Messenger.',
        'List Pages, manage posts, comments and Messenger conversations.',
      ),
      tr(
        'حدّد الصفحة التي تريد إدارتها من هذه المساحة.',
        'Select the Page to manage from this workspace.',
      ),
      tr(
        'راجع اسم الصفحة واسم الشركة قبل إتمام الربط.',
        'Check the Page and workspace names before connecting.',
      ),
    ],
    'x': [
      tr(
        'استخدم الحساب المصرح له بالنشر باسم الشركة.',
        'Choose the X account authorized to post for the business.',
      ),
      tr(
        'قراءة المنشورات وكتابتها والوصول للردود والرسائل المسموحة. قد تنطبق تكاليف استخدام.',
        'Read and write posts, replies and eligible DMs. API usage fees may apply.',
      ),
      tr(
        'تحقق من معرّف الحساب الذي فوّض التطبيق.',
        'Check the handle authorizing this application.',
      ),
      tr(
        'تعديل المنشور غير متاح هنا. حذف النسخة وإعادة النشر يؤدي لفقد تفاعلاتها.',
        'Editing is unavailable here. Reposting creates a separate conversation.',
      ),
    ],
  };
  panel(
    platformName(p),
    (ctx, set) => vlist([
      Row(
        children: [
          for (int i = 0; i < 4; i++)
            Expanded(
              child: Container(
                height: 4,
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: i <= step ? brand : line,
                  borderRadius: rad(),
                ),
              ),
            ),
        ],
      ),
      gap,
      sub(tr('الخطوة ${step + 1} من 4', 'Step ${step + 1} of 4')),
      s8,
      tx(titles[step], weight: heavy, size: 20),
      gap,
      tx(details[p]![step], color: muted),
      gap,
      if (step == 2 && app.demo)
        input(
          tr('اسم تجريبي', 'Demo handle'),
          initial: handle,
          change: (s) => handle = s,
        ),
      if (step == 3 && app.demo)
        tile(I.link, handle, null, start: social(p), desc: app.w['name']),
      gap,
      hint(
        app.demo
            ? tr(
                'محاكاة فقط • لا توجد عملية تفويض حقيقية',
                'Simulation only • No actual authorization',
              )
            : tr(
                p == 'x'
                    ? 'ربط X غير مفعّل بعد.'
                    : 'سيفتح Meta لتسجيل الدخول واختيار الحساب.',
                p == 'x'
                    ? 'X connection is not enabled yet.'
                    : 'Meta will open to sign in and choose an account.',
              ),
      ),
      gap,
      Row(
        children: [
          if (step > 0) ...[
            btn(tr('رجوع', 'Back'), () => set(() => step--)),
            sp,
          ],
          Expanded(
            child: btn(
              step == 3
                  ? app.demo
                        ? tr('ربط تجريبي', 'Simulate connection')
                        : p == 'x'
                        ? tr('إنهاء', 'Finish')
                        : tr('متابعة إلى Meta', 'Continue to Meta')
                  : tr('التالي', 'Next'),
              () {
                if (step == 2 && handle.trim().isEmpty) return;
                if (step < 3) {
                  set(() => step++);
                  return;
                }
                if (app.demo && app.can('accounts')) {
                  if (existing != null) {
                    existing['active'] = true;
                    existing['name'] = handle.trim();
                  } else {
                    app.list('accounts').add({
                      'name': handle.trim(),
                      'type': p,
                      'active': true,
                      'id': uid(),
                    });
                  }
                  app.changed();
                }
                closePanel(ctx);
                if (!app.demo && (p == 'facebook' || p == 'instagram')) {
                  unawaited(connectMeta(p));
                } else if (!app.demo && p == 'x') {
                  toast(
                    tr(
                      'ربط X غير مفعّل بعد.',
                      'X connection is not enabled yet.',
                    ),
                  );
                }
              },
              full: true,
              primary: true,
            ),
          ),
        ],
      ),
    ]),
  );
}
