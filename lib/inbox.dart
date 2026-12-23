part of 'main.dart';

Widget chatRow(RowData c, VoidCallback onTap) {
  final m = rows(c['messages']).last;
  return tap(
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Stack(
            children: [
              avatar(c['name'], index: app.chats.indexOf(c)),
              Positioned(
                bottom: 0,
                right: 0,
                child: CircleAvatar(
                  radius: 9,
                  backgroundColor: paper,
                  child: social(c['account'], size: 13),
                ),
              ),
            ],
          ),
          sp,
          Expanded(
            child: vlist([
              Row(
                children: [
                  Expanded(
                    child: tx(
                      c['name'],
                      weight: c['unread'] ? heavy : bold,
                      max: 1,
                    ),
                  ),
                  sub(dateLabel(m['at'], 'h:mm a')),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: sub(translated(m, 'body'), max: 1)),
                  if (c['unread'] == true)
                    Icon(Icons.circle, size: 8, color: brand),
                ],
              ),
            ]),
          ),
        ],
      ),
    ),
    onTap,
  );
}

class Inbox extends StatefulWidget {
  const Inbox({super.key});
  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  String query = '', platform = '*';
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final labels = [
      tr('الكل', 'All'),
      tr('الرسائل', 'Messages'),
      tr('التعليقات', 'Comments'),
      tr('غير المقروءة', 'Unread'),
      tr('مغلقة', 'Closed'),
    ];
    final results = app.chats.where(
      (c) =>
          c['done'] == (tab == 4) &&
          (tab != 1 || !c['comment']) &&
          (tab != 2 || c['comment']) &&
          (tab != 3 || c['unread']) &&
          (platform == '*' || app.account(c['account'])['type'] == platform) &&
          ('${c['name']} ${rows(c['messages']).map((m) => translated(m, 'body')).join(" ")}')
              .toLowerCase()
              .contains(query.toLowerCase()),
    );
    return vlist([
      input(
        tr('ابحث باسم العميل أو نص الرسالة', 'Search messages and names'),
        icon: I.search,
        change: (n) => setState(() => query = n),
      ),
      gap,
      strip([
        for (int i = 0; i < labels.length; i++)
          choice(labels[i], tab == i, () => setState(() => tab = i)),
      ]),
      s8,
      strip([
        for (final p in platforms)
          choice(
            platformName(p),
            platform == p,
            () => setState(() => platform = platform == p ? '*' : p),
            before: social(p, size: 15),
          ),
      ]),
      gap,
      if (!app.demo && app.list('accounts').isNotEmpty) ...[
        btn(
          tr('تحديث الرسائل والتعليقات', 'Sync messages & comments'),
          () => app.call('inbox_sync'),
          icon: I.refreshCw,
        ),
        s8,
      ],
      if (results.isEmpty)
        emptyState(
          I.inbox,
          tr('لا توجد محادثات', 'No conversations'),
          tr(
            'ستظهر الرسائل والتعليقات المطابقة هنا',
            'Matching messages and comments will appear here.',
          ),
        )
      else
        box(
          separated(results.map((c) => chatRow(c, () => conversation(c)))),
          pad: 14,
        ),
    ]);
  }
}

void conversation(RowData c) {
  final wasUnread = c['unread'] == true;
  if (wasUnread) {
    if (app.demo) {
      c['unread'] = false;
      app.changed();
    } else {
      c['unread'] = false;
      app.emit();
      unawaited(app.call('chat_update', {'chatId': c['id'], 'unread': false}));
    }
  }
  final reply = TextEditingController();
  final comment = c['comment'] == true;
  panel(c['name'], (ctx, set) {
    final thread = rows(c['messages']);
    Future<void> send() async {
      final s = reply.text.trim();
      if (s.isEmpty) return;
      if (!app.demo) {
        final ok = await app.call('reply', {'chatId': c['id'], 'text': s});
        if (!ok) return;
        reply.clear();
        set(() {});
        return;
      }
      thread.add({
        'body': s,
        'own': true,
        'pending': app.offline,
        'at': DateTime.now().toIso8601String(),
      });
      reply.clear();
      c['done'] = false;
      app.chats.remove(c);
      app.chats.insert(0, c);
      app.changed();
      set(() {});
    }

    return vlist([
      Row(
        children: [
          social(c['account']),
          sp,
          Expanded(
            child: sub(
              comment
                  ? tr('تعليق عام', 'Public comment')
                  : tr('رسالة خاصة', 'Private message'),
            ),
          ),
          if (app.can('reply'))
            link(
              c['done']
                  ? tr('إعادة فتح', 'Reopen')
                  : tr('إغلاق المحادثة', 'Resolve'),
              () async {
                if (app.demo) {
                  c['done'] = !c['done'];
                  app.changed();
                  closePanel(ctx);
                } else {
                  final ok = await app.call('chat_update', {
                    'chatId': c['id'],
                    'done': !c['done'],
                  });
                  if (ok && ctx.mounted) closePanel(ctx);
                }
              },
            ),
        ],
      ),
      const Divider(),
      gap,
      for (final m in thread) ...[
        Align(
          alignment: m['own']
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: .84,
            child: box(
              vlist([
                tx(translated(m, 'body')),
                s8,
                sub(
                  m['pending'] == true
                      ? tr('بانتظار الاتصال', 'Queued')
                      : dateLabel(m['at']),
                ),
              ]),
              pad: 12,
              border: m['own'] ? brand : line,
            ),
          ),
        ),
        gap,
      ],
      if (app.can('reply') && !c['done']) ...[
        if (app.demo) ...[
          hint(
            tr(
              'الردود تجريبية على هذا الجهاز',
              'Replies are simulated locally',
            ),
          ),
          s8,
        ],
        input(
          comment
              ? tr('اكتب ردًا عامًا', 'Write a public reply')
              : tr('اكتب رسالتك', 'Write a message'),
          controller: reply,
          lines: 2,
          limit: 1000,
        ),
        btn(
          comment
              ? tr('الرد على التعليق', 'Reply to comment')
              : tr('إرسال الرد', 'Send reply'),
          send,
          icon: I.send,
          primary: true,
        ),
      ],
    ]);
  }, width: 570);
}

Widget notifications() => vlist([
  ...inviteTiles(),
  if (app.list('events').isEmpty)
    emptyState(
      I.bell,
      tr('لا توجد إشعارات', 'No notifications'),
      tr('ستظهر التنبيهات هنا', 'Updates will appear here'),
    )
  else ...[
    Align(
      alignment: AlignmentDirectional.centerEnd,
      child: link(tr('تحديد الكل كمقروء', 'Mark all read'), () {
        for (final e in app.list('events')) {
          e['read'] = true;
        }
        app.changed();
      }),
    ),
    box(
      separated(
        app
            .list('events')
            .map(
              (e) => tile(
                I.bell,
                translated(e, 'ar'),
                () {
                  e['read'] = true;
                  app.changed();
                  app.go(e['page']);
                },
                desc: dateLabel(e['date']),
                end: e['read'] == true
                    ? null
                    : Icon(Icons.circle, size: 8, color: brand),
              ),
            ),
      ),
    ),
  ],
]);
