part of 'main.dart';

String roleName(String r) => switch (r) {
  'owner' => tr('المالك', 'Owner'),
  'admin' => tr('مدير', 'Admin'),
  'editor' => tr('محرر', 'Editor'),
  'reviewer' => tr('مراجع', 'Reviewer'),
  'support' => tr('خدمة العملاء', 'Support'),
  _ => tr('مشاهد', 'Viewer'),
};
String scope(String role) => switch (role) {
  'admin' => tr(
    'يدير الحسابات والأعضاء والمحتوى',
    'Accounts, team and content',
  ),
  'editor' => tr(
    'يجهّز المسودات ويرسلها للمراجعة',
    'Prepare and submit drafts',
  ),
  'reviewer' => tr('يعتمد المنشورات أو يعيدها', 'Approve or return posts'),
  'support' => tr(
    'يرد على الرسائل والتعليقات',
    'Reply to messages and comments',
  ),
  _ => tr('قراءة فقط', 'Read only'),
};
Future<void> signOut() async {
  if (app.working) return;
  if (!await confirm(
    tr('تسجيل الخروج؟', 'Sign out?'),
    app.pendingId.isNotEmpty
        ? tr(
            'ستفقد التغييرات غير المتزامنة على هذا الجهاز.',
            'Unsynced changes will be lost on this device.',
          )
        : app.demo
        ? tr(
            'تظل بيانات التجربة محفوظة على الجهاز.',
            'The demo stays on this device.',
          )
        : tr(
            'ستحتاج إلى رمز تحقق للدخول مرة أخرى.',
            'You will need a code to sign in again.',
          ),
    yes: tr('خروج', 'Sign out'),
  ))
    return;
  await app.logout();
}

void workspaces() {
  panel(
    tr('مساحات العمل', 'Workspaces'),
    (ctx, _) => vlist([
      for (final w in app.spaces)
        tile(
          I.building2,
          w['name'],
          () {
            app.select(w['id']);
            closePanel(ctx);
          },
          desc: roleName(w['role']),
          end: w['id'] == app.w['id'] ? Icon(I.check, color: brand) : null,
        ),
      gap,
      btn(
        tr('إضافة شركة', 'Add workspace'),
        () {
          closePanel(ctx);
          editName('create');
        },
        icon: I.plus,
        primary: true,
      ),
    ]),
  );
}

void editName(String op) {
  String name = op == 'profile'
      ? app.name
      : op == 'rename'
      ? app.w['name']
      : '';
  final label = op == 'profile'
      ? tr('الاسم الكامل', 'Full name')
      : tr('اسم الشركة', 'Company name');
  panel(
    label,
    (ctx, _) => vlist([
      input(label, initial: name, change: (s) => name = s, limit: 80),
      gap,
      btn(tr('حفظ', 'Save'), () async {
        if (name.trim().isEmpty) return;
        name = name.trim();
        closePanel(ctx);
        if (app.demo) {
          if (op == 'create') {
            final w = clone(space(name, app.name, app.phone));
            app.spaces.add(w);
            app.select(w['id']);
          }
          if (op == 'rename') {
            app.w['name'] = name;
          }
          if (op == 'profile') {
            app.name = name;
            for (final w in app.spaces) {
              for (final m in rows(w['members'])) {
                if (m['phone'] == app.phone) m['name'] = name;
              }
            }
          }
          app.changed();
        } else if (await app.call(op, {'name': name}) && op == 'create') {
          app.go(0);
        }
      }, primary: true),
    ]),
  );
}

List<Widget> inviteTiles() => [
  for (final i in app.invites)
    Padding(
      padding: const EdgeInsets.only(top: 14),
      child: box(
        vlist([
          tx(
            tr('دعوة للانضمام إلى ${i['name']}', 'Invitation to ${i['name']}'),
            weight: bold,
          ),
          sub(roleName(i['role'])),
          s8,
          Wrap(
            spacing: 10,
            children: [
              btn(
                tr('قبول', 'Accept'),
                () => app.call('accept', {'id': i['id']}),
                primary: true,
                small: true,
              ),
              btn(
                tr('رفض', 'Decline'),
                () => app.call('decline', {'id': i['id']}),
                small: true,
              ),
            ],
          ),
        ]),
      ),
    ),
];
Widget teamPage() => vlist([
  titleRow(
    tr('الأعضاء والدعوات', 'Members & invites'),
    end: app.can('team')
        ? btn(
            tr('دعوة عضو', 'Invite'),
            () => memberEditor(),
            icon: I.userPlus,
            small: true,
            primary: true,
          )
        : null,
  ),
  gap,
  box(
    separated(
      app.list('members').map((m) {
        final may =
            app.can('team') &&
            m['role'] != 'owner' &&
            m['phone'] != app.phone &&
            (app.w['role'] == 'owner' || m['role'] != 'admin');
        return tile(
          I.user,
          m['name'],
          may ? () => memberEditor(m) : null,
          start: avatar(m['name'], index: roles.indexOf(m['role'])),
          desc: m['pending']
              ? tr('دعوة معلّقة', 'Pending invitation')
              : m['phone'] == ''
              ? null
              : '\u200e${m['phone']}',
          end: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              band(
                roleName(m['role']),
                m['pending'] ? gold : brand,
                dot: false,
              ),
              if (may)
                ib(
                  I.ellipsis,
                  tr('إدارة العضو', 'Manage member'),
                  () => memberEditor(m),
                ),
            ],
          ),
        );
      }),
    ),
  ),
  gap,
  hint(
    tr(
      'لكل شركة فريق مستقل. تظهر الدعوة لصاحب الرقم بعد التحقق والدخول.',
      'Members belong to one workspace. Invitations appear after phone verification.',
    ),
  ),
  ...inviteTiles(),
]);
void memberEditor([RowData? m]) {
  var phone = m?['phone'] as String? ?? '+20',
      role = m?['role'] as String? ?? 'editor';
  String? error;
  panel(
    m == null ? tr('دعوة عضو', 'Invite member') : m['name'],
    (ctx, set) => vlist([
      if (m == null) ...[
        input(
          '+20',
          initial: phone,
          change: (s) => phone = s,
          type: TextInputType.phone,
          dir: TextDirection.ltr,
        ),
        if (error != null) tx(error!, color: red),
        gap,
      ],
      tx(tr('صلاحيات العضو', 'Member role'), weight: bold),
      s8,
      for (final r in roles.skip(app.w['role'] == 'owner' ? 1 : 2))
        tile(
          role == r ? I.circleCheck : I.circle,
          roleName(r),
          () => set(() => role = r),
          color: role == r ? brand : null,
          desc: scope(r),
          end: const SizedBox(),
        ),
      gap,
      btn(
        m == null
            ? tr('إضافة الدعوة', 'Create invitation')
            : tr('حفظ الدور', 'Save role'),
        () {
          phone = asciiPhone(phone);
          if (!validPhone(phone)) {
            set(
              () => error = tr(
                'راجع الرقم ورمز الدولة',
                'Check country code and phone',
              ),
            );
            return;
          }
          if (m == null &&
              app.list('members').any((e) => e['phone'] == phone)) {
            set(() => error = tr('الرقم مضاف بالفعل', 'Already added'));
            return;
          }
          closePanel(ctx);
          if (!app.demo) {
            app.call(m == null ? 'invite' : 'role', {
              'phone': phone,
              'role': role,
            });
            return;
          }
          if (m == null) {
            app.list('members').add({
              'phone': phone,
              'name': phone,
              'role': role,
              'pending': true,
            });
          } else {
            m['role'] = role;
          }
          app.changed();
        },
        primary: true,
      ),
      if (m != null) ...[
        s8,
        btn(
          m['pending']
              ? tr('إلغاء الدعوة', 'Revoke invite')
              : tr('إزالة العضو', 'Remove member'),
          () async {
            if (!await confirm(
              tr('إزالة من الشركة؟', 'Remove from workspace?'),
              m['name'],
            ))
              return;
            closePanel(ctx);
            if (app.demo) {
              app.list('members').remove(m);
              app.changed();
            } else {
              app.call('remove', {'phone': phone});
            }
          },
          danger: true,
        ),
      ],
    ]),
  );
}

Widget settingsPage() {
  Widget group(String name, List<Widget> content) => vlist([
    tx(name, weight: bold, size: 16),
    s8,
    box(separated(content), pad: 12),
    const SizedBox(height: 22),
  ]);
  Future<void> quick(bool on) async {
    if (await app.authenticate()) {
      app.quick = on;
      await app.prefs.setBool('quick', on);
      app.emit();
    }
  }

  return vlist([
    group(tr('الحساب', 'Account'), [
      tile(
        I.user,
        app.name,
        () => editName('profile'),
        start: avatar(app.name),
        desc: '\u200e${app.phone}',
      ),
      tile(
        I.building2,
        app.w['name'],
        workspaces,
        desc: tr('تبديل الشركة أو إضافة شركة', 'Switch or add a workspace'),
      ),
      if (app.can('workspace'))
        tile(
          I.pencil,
          tr('تعديل اسم الشركة', 'Rename workspace'),
          () => editName('rename'),
        ),
      for (final i in [6, 7]) tile(icons[i], sections[i], () => app.go(i)),
    ]),
    group(tr('التفضيلات', 'Preferences'), [
      tile(
        I.languages,
        tr('اللغة', 'Language'),
        () => locale(!app.english),
        end: Wrap(
          spacing: 6,
          children: [
            choice('العربية', !app.english, () => locale(false)),
            choice('English', app.english, () => locale(true)),
          ],
        ),
      ),
      tile(
        I.moon,
        tr('الوضع الداكن', 'Dark mode'),
        () => darkMode(!app.dark),
        end: Switch.adaptive(value: app.dark, onChanged: darkMode),
      ),
      tile(
        I.fingerprint,
        tr('الدخول السريع', 'Quick unlock'),
        phoneOS ? () => quick(!app.quick) : null,
        desc: phoneOS
            ? tr(
                'بصمة الوجه أو الإصبع أو رمز قفل الجهاز',
                'Face ID, fingerprint or device passcode',
              )
            : tr('متاح من تطبيق الهاتف', 'Available in the mobile app'),
        end: Switch.adaptive(
          value: app.quick,
          onChanged: phoneOS ? quick : null,
        ),
      ),
      if (app.quick)
        tile(I.lock, tr('قفل الآن', 'Lock now'), () {
          app.locked = true;
          app.emit();
        }),
    ]),
    group(tr('البيانات والمزامنة', 'Data and sync'), [
      tile(
        app.offline ? I.cloudOff : I.cloud,
        app.offline
            ? tr('دون اتصال', 'Offline')
            : tr('مزامنة الآن', 'Sync now'),
        app.working ? null : app.sync,
        desc: app.pendingId != ''
            ? tr('مسودات بانتظار المزامنة', 'Pending draft sync')
            : tr(
                'عمليات معلقة • ${pendingCount(app.w)}',
                'Pending actions • ${pendingCount(app.w)}',
              ),
        end: Icon(I.refreshCw, color: muted),
      ),
      if (app.slow) const Skeleton(),
      if (app.conflict) ...[
        hint(
          tr(
            'تغيّرت النسخة على الخادم. انسخ نصوص المسودات قبل تحميل نسخة الخادم.',
            'The workspace changed. Copy your drafts before loading the server version.',
          ),
          color: gold,
        ),
        tile(
          I.copy,
          tr('نسخ نصوص المسودات', 'Copy draft texts'),
          () => Clipboard.setData(
            ClipboardData(
              text: rows(
                app.spaces.firstWhere((e) => e['id'] == app.pendingId)['posts'],
              ).map((p) => p['text']).join('\n\n'),
            ),
          ),
        ),
        tile(
          I.refreshCw,
          tr('تحميل نسخة الخادم', 'Load server version'),
          () async {
            if (await confirm(
              tr('استبدال التغييرات المحلية؟', 'Replace local changes?'),
              tr(
                'سيتم فقدان أي تعديل لم تتم مزامنته.',
                'Unsynced data will be lost.',
              ),
            ))
              app.call('discard');
          },
          color: red,
        ),
      ],
      if (app.demo) ...[
        tile(
          I.wifiOff,
          tr('محاكاة انقطاع الاتصال', 'Simulate offline mode'),
          null,
          end: Switch.adaptive(
            value: app.manualOffline,
            onChanged: (v) {
              app.manualOffline = v;
              app.emit();
              if (!v) app.sync();
            },
          ),
        ),
        tile(I.rotateCcw, tr('إعادة تعيين التجربة', 'Reset demo'), () async {
          if (await confirm(
            tr('مسح بيانات التجربة؟', 'Reset demo data?'),
            tr(
              'يشمل هذا كل الشركات التجريبية على هذا الجهاز.',
              'All demo workspaces on this device will reset.',
            ),
          )) {
            app.spaces = demoSpaces().map(clone).toList();
            app.name = 'عمر عادل';
            app.select(app.spaces.first['id']);
          }
        }),
      ],
    ]),
    btn(tr('تسجيل الخروج', 'Sign out'), signOut, danger: true, icon: I.logOut),
  ]);
}
