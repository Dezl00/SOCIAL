part of 'main.dart';

List<String> get sections => [
  tr('الرئيسية', 'Home'),
  tr('المنشورات', 'Posts'),
  tr('التقويم', 'Calendar'),
  tr('صندوق الوارد', 'Inbox'),
  tr('التحليلات', 'Analytics'),
  tr('مكتبة الوسائط', 'Media library'),
  tr('الحسابات المرتبطة', 'Social accounts'),
  tr('فريق العمل', 'Team'),
  tr('الإعدادات', 'Settings'),
  tr('الإشعارات', 'Notifications'),
];
const icons = [
  I.layoutDashboard,
  I.files,
  I.calendarDays,
  I.inbox,
  I.chartNoAxesCombined,
  I.images,
  I.link2,
  I.users,
  I.settings,
  I.bell,
];
Widget browseAll(int n) => link(tr('عرض الكل', 'View all'), () => app.go(n));
Widget workspaceBtn({bool small = false}) => tap(
  Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: small ? 32 : 36,
        height: small ? 32 : 36,
        decoration: BoxDecoration(borderRadius: rad(10), color: tint(brand)),
        child: Icon(I.building2, color: brand, size: 20),
      ),
      sp,
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tx(app.w['name'], weight: bold, max: 1, size: 14),
            if (!small) sub(roleName(app.w['role'])),
          ],
        ),
      ),
      const SizedBox(width: 6),
      Icon(I.chevronsUpDown, size: 16, color: muted),
    ],
  ),
  workspaces,
);
Widget navItem(int n, BuildContext context, {bool drawer = false}) {
  final selected = app.page == n;
  final color = selected ? brand : muted;
  return Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: tap(
      AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected ? tint(brand) : null,
          borderRadius: rad(11),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 13),
        child: Row(
          children: [
            Icon(icons[n], size: 19, color: color),
            const SizedBox(width: 13),
            Expanded(
              child: tx(
                sections[n],
                size: 14,
                weight: selected ? heavy : FontWeight.w500,
                color: selected ? color : ink,
              ),
            ),
            if (n == 3 && app.unread > 0)
              band('${app.unread}', brand, dot: false),
          ],
        ),
      ),
      () {
        if (drawer) Navigator.pop(context);
        app.go(n);
      },
    ),
  );
}

Widget sidebar(BuildContext context, {bool drawer = false}) => Container(
  width: 242,
  padding: const EdgeInsets.symmetric(horizontal: 16),
  decoration: BoxDecoration(
    border: BorderDirectional(end: BorderSide(color: line)),
  ),
  child: Column(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 19, 10, 20),
        child: Row(
          children: [
            logo(),
            const Spacer(),
            if (drawer)
              ib(I.x, tr('إغلاق', 'Close'), () => Navigator.pop(context)),
          ],
        ),
      ),
      box(workspaceBtn(), pad: 11, radius: 13),
      gap,
      Expanded(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            for (int i = 0; i <= 5; i++) navItem(i, context, drawer: drawer),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(13, 19, 0, 10),
              child: sub(tr('إدارة المساحة', 'Workspace')),
            ),
            for (int i = 6; i <= 8; i++) navItem(i, context, drawer: drawer),
          ],
        ),
      ),
      Divider(color: line),
      tile(
        I.user,
        app.name,
        () {
          if (drawer) Navigator.pop(context);
          app.go(8);
        },
        start: avatar(app.name, index: 2),
        desc: app.demo ? tr('وضع تجريبي', 'Demo mode') : '\u200e${app.phone}',
        end: const Icon(I.ellipsis, size: 18),
      ),
    ],
  ),
);
Widget bell() => Stack(
  children: [
    ib(I.bell, sections[9], () => app.go(9)),
    if (app.list('events').any((e) => e['read'] != true) ||
        app.invites.isNotEmpty)
      Positioned(
        top: 8,
        right: 10,
        child: IgnorePointer(
          child: Container(
            height: 9,
            width: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: red,
              border: Border.all(color: paper, width: 1.5),
            ),
          ),
        ),
      ),
  ],
);

class Shell extends StatelessWidget {
  const Shell({super.key});
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 1050,
        mobile = width < 720,
        ios = phoneOS && defaultTargetPlatform == TargetPlatform.iOS;
    final p = app.page;
    final Widget body = switch (p) {
      0 => Dashboard(),
      1 => Posts(),
      2 => Calendar(),
      3 => Inbox(),
      4 => Dashboard(report: true),
      5 => LibraryPage(),
      6 => accountsPage(),
      7 => teamPage(),
      8 => settingsPage(),
      _ => notifications(),
    };
    final action = app.can('write') && [0, 1, 2, 4].contains(p);
    final h = mobile ? 17.0 : 32.0;
    final bottom = Row(
      children: [
        for (final n in [0, 1, -1, 3, 8])
          Expanded(
            child: n == -1
                ? Center(
                    heightFactor: 1,
                    child: tap(
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: brand,
                          borderRadius: rad(15),
                        ),
                        child: Icon(
                          app.can('write') ? I.plus : I.calendarDays,
                          color: paper,
                          size: 25,
                        ),
                      ),
                      () => app.can('write') ? compose() : app.go(2),
                      label: app.can('write')
                          ? tr('منشور جديد', 'New post')
                          : sections[2],
                    ),
                  )
                : tap(
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icons[n],
                            size: 21,
                            color: p == n ? brand : muted,
                          ),
                          const SizedBox(height: 4),
                          tx(
                            n == 3 ? tr('الوارد', 'Inbox') : sections[n],
                            size: 11,
                            weight: p == n ? heavy : FontWeight.w500,
                            color: p == n ? brand : muted,
                            max: 1,
                          ),
                        ],
                      ),
                    ),
                    () => app.go(n),
                  ),
          ),
      ],
    );
    return PopScope(
      canPop: p == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) app.go(0);
      },
      child: Scaffold(
        extendBody: ios,
        drawer: desktop
            ? null
            : Drawer(
                elevation: 0,
                backgroundColor: paper,
                width: 265,
                child: SafeArea(
                  child: Builder(builder: (ctx) => sidebar(ctx, drawer: true)),
                ),
              ),
        bottomNavigationBar: desktop
            ? null
            : SafeArea(
                top: false,
                child: Container(
                  margin: ios
                      ? const EdgeInsets.fromLTRB(12, 4, 12, 8)
                      : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    border: ios
                        ? Border.all(color: line)
                        : Border(top: BorderSide(color: line)),
                    borderRadius: ios ? rad(28) : null,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (ios)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: UiKitView(
                              key: ValueKey(app.dark),
                              viewType: 'nasaq/glass',
                              creationParams: {'dark': app.dark},
                              creationParamsCodec: const StandardMessageCodec(),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: bottom,
                      ),
                    ],
                  ),
                ),
              ),
        body: SafeArea(
          bottom: desktop,
          child: Row(
            children: [
              if (desktop) sidebar(context),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: mobile ? 62 : 72,
                      padding: EdgeInsets.symmetric(
                        horizontal: mobile ? 10 : h,
                      ),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: line)),
                      ),
                      child: Row(
                        children: [
                          if (!desktop) ...[
                            Builder(
                              builder: (ctx) => ib(
                                I.menu,
                                tr('القائمة', 'Menu'),
                                () => Scaffold.of(ctx).openDrawer(),
                              ),
                            ),
                            sp,
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: workspaceBtn(small: true),
                              ),
                            ),
                          ] else ...[
                            Icon(I.calendarDays, size: 17, color: muted),
                            sp,
                            sub(
                              dateLabel(
                                DateTime.now().toIso8601String(),
                                'EEEE، d MMMM yyyy',
                              ),
                            ),
                            const Spacer(),
                          ],
                          if (app.demo) ...[
                            band(tr('تجريبي', 'Demo'), gold, dot: false),
                            if (!mobile) sp,
                          ],
                          if (!mobile) ...[
                            ib(
                              app.dark ? I.sun : I.moon,
                              tr('المظهر', 'Theme'),
                              () => darkMode(!app.dark),
                            ),
                            sp,
                          ],
                          bell(),
                        ],
                      ),
                    ),
                    if (app.offline || app.pendingId.isNotEmpty)
                      Container(
                        color: tint(gold),
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 18,
                        ),
                        child: tap(
                          hint(
                            app.offline
                                ? tr(
                                    'بدون اتصال • تعمل على نسخة محلية',
                                    'Offline • Using local data',
                                  )
                                : tr(
                                    'تغييرات محلية بانتظار المزامنة',
                                    'Waiting to sync local changes',
                                  ),
                            icon: I.cloudOff,
                            color: gold,
                          ),
                          () => app.go(8),
                        ),
                      ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1550),
                          child: ListView(
                            key: ValueKey(p),
                            padding: EdgeInsets.fromLTRB(
                              h,
                              mobile ? 16 : 26,
                              h,
                              ios ? 120 : 34,
                            ),
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: tx(
                                      p == 0
                                          ? tr('نظرة عامة', 'Overview')
                                          : sections[p],
                                      size: mobile ? 23 : 28,
                                      weight: heavy,
                                    ),
                                  ),
                                  if (action && (!mobile || p != 0))
                                    btn(
                                      tr('منشور جديد', 'New post'),
                                      () => compose(),
                                      icon: I.plus,
                                      primary: true,
                                      small: mobile,
                                    ),
                                  if (p == 0 && mobile)
                                    ib(
                                      I.calendarDays,
                                      sections[2],
                                      () => app.go(2),
                                      outlined: true,
                                    ),
                                  if (p == 8)
                                    ib(
                                      I.refreshCw,
                                      tr('مزامنة', 'Sync'),
                                      app.working ? null : app.sync,
                                    ),
                                ],
                              ),
                              SizedBox(height: mobile ? 16 : 23),
                              body,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
