part of 'main.dart';

Widget postRow(RowData p, {bool compact = false}) => LayoutBuilder(
  builder: (ctx, b) {
    final slim = b.maxWidth < 480;
    return tap(
      Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
        child: Row(
          children: [
            photo(p['asset'], width: slim ? 48 : 64, height: slim ? 48 : 55),
            sp,
            Expanded(
              child: vlist([
                tx(translated(p, 'text'), weight: bold, max: 1),
                const SizedBox(height: 5),
                Row(
                  children: [
                    if (!slim || b.maxWidth > 345) ...[
                      networks(p['dest'].keys),
                      sp,
                    ],
                    Expanded(child: sub(dateLabel(p['date']), max: 1)),
                  ],
                ),
              ]),
            ),
            const SizedBox(width: 6),
            status(statusOf(p)),
            if (!compact && !slim)
              ib(I.ellipsis, tr('إدارة', 'Manage'), () => postDetails(p)),
          ],
        ),
      ),
      () => postDetails(p),
    );
  },
);

class Posts extends StatefulWidget {
  const Posts({super.key});
  @override
  State<Posts> createState() => _PostsState();
}

class _PostsState extends State<Posts> {
  String filter = 'all', search = '', channel = 'all';
  @override
  Widget build(BuildContext context) {
    final results = app.posts
        .where(
          (p) =>
              (filter == 'all' || p['dest'].containsValue(filter)) &&
              (channel == 'all' || p['dest'].containsKey(channel)) &&
              translated(
                p,
                'text',
              ).toLowerCase().contains(search.toLowerCase()),
        )
        .toList();
    return vlist([
      Row(
        children: [
          Expanded(
            child: input(
              tr('ابحث في المنشورات', 'Search posts'),
              icon: I.search,
              change: (s) => setState(() => search = s),
            ),
          ),
          sp,
          ib(
            I.listFilter,
            tr('تصفية بالحساب', 'Filter by account'),
            () => panel(
              tr('تصفية بالحساب', 'Filter by account'),
              (ctx, _) => vlist([
                for (final a in [
                  {'id': 'all', 'name': tr('كل الحسابات', 'All accounts')},
                  ...app.list('accounts'),
                ])
                  tile(
                    I.layers,
                    a['name'],
                    () {
                      setState(() => channel = a['id']);
                      closePanel(ctx);
                    },
                    start: a['id'] == 'all' ? null : social(a['id']),
                    end: channel == a['id']
                        ? Icon(I.check, color: brand)
                        : null,
                  ),
              ]),
            ),
            outlined: true,
            c: channel == 'all' ? ink : brand,
          ),
        ],
      ),
      gap,
      strip([
        for (final s in ['all', ...states])
          choice(stateName(s), filter == s, () => setState(() => filter = s)),
      ]),
      gap,
      if (results.isEmpty)
        emptyState(
          I.files,
          tr('لا توجد منشورات هنا', 'No matching posts'),
          tr(
            'جرّب فلترًا آخر أو أنشئ منشورًا',
            'Try another filter or create a post',
          ),
        )
      else
        box(separated(results.take(limit).map((p) => postRow(p))), pad: 12),
      if (results.length > limit)
        link(tr('عرض المزيد', 'Show more'), () => setState(() => limit += 30)),
    ]);
  }

  int limit = 30;
}

Future<void> postDetails(RowData p) async {
  final d = p['dest'] as RowData;
  final published = d.containsValue('live');
  final review = d.containsValue('review');
  await panel(tr('تفاصيل المنشور', 'Post details'), (ctx, set) {
    Future<void> change(List<String> ids, String st) async {
      if (st == 'deleted' &&
          !await confirm(
            tr('حذف المنشور؟', 'Delete post?'),
            tr(
              'سيُحذف من الوجهات المحددة فقط.',
              'Only selected destinations will be affected.',
            ),
            yes: tr('حذف', 'Delete'),
          ))
        return;
      if (!ctx.mounted) return;
      for (final k in ids) {
        d[k] = st;
      }
      if (st == 'live') p['date'] = DateTime.now().toIso8601String();
      closePanel(ctx);
      await app.draftsChanged();
    }

    return vlist([
      if (p['asset'] != null) ...[photo(p['asset'], height: 210), gap],
      tx(translated(p, 'text'), size: 16),
      s8,
      sub(dateLabel(p['date'])),
      gap,
      if (app.demo) ...[
        hint(
          tr(
            'محاكاة محلية للنتائج على كل منصة',
            'Simulated delivery per platform',
          ),
        ),
        s8,
      ],
      for (final id in d.keys) ...[
        Row(
          children: [
            social(id),
            sp,
            Expanded(child: tx(platformName(app.account(id)['type']), max: 1)),
            status(d[id]),
            if (d[id] == 'live' &&
                app.account(id)['type'] == 'facebook' &&
                app.can('publish'))
              ib(I.pencil, tr('تعديل النص', 'Edit text'), () {
                closePanel(ctx);
                compose(original: p, liveId: id);
              }),
            if (['failed', 'queued'].contains(d[id]) &&
                app.can('publish') &&
                !app.offline)
              ib(
                I.refreshCw,
                tr('إعادة المحاولة', 'Retry'),
                () =>
                    change([id], app.account(id)['active'] ? 'live' : 'failed'),
              ),
            if (d[id] != 'deleted' &&
                (app.can('publish') || app.can('write') && d[id] == 'draft'))
              ib(
                I.trash2,
                tr('حذف النسخة', 'Delete copy'),
                () => change([id], 'deleted'),
                c: red,
              ),
          ],
        ),
        if (p['versions']?[id] != null) sub(p['versions'][id]),
        if (d[id] == 'failed')
          hint(
            tr(
              'تعذّرت المحاكاة. راجع ربط الحساب وأعد المحاولة.',
              'Check account access and retry.',
            ),
            color: red,
          ),
        const Divider(height: 20),
      ],
      if (review && app.can('publish')) ...[
        btn(
          tr('اعتماد ونشر', 'Approve and publish'),
          () => change(
            d.keys.where((k) => d[k] == 'review').toList(),
            app.offline ? 'queued' : 'live',
          ),
          primary: true,
        ),
        s8,
        btn(
          tr('إعادة إلى المسودات', 'Return to drafts'),
          () => change(d.keys.where((k) => d[k] == 'review').toList(), 'draft'),
        ),
        s8,
      ],
      if (!published && !review && app.can('write') && statusOf(p) != 'deleted')
        btn(tr('تعديل المنشور', 'Edit post'), () {
          closePanel(ctx);
          compose(original: p);
        }, icon: I.pencil),
      if (app.can('write')) ...[
        s8,
        btn(tr('نسخ كمنشور جديد', 'Reuse as new post'), () {
          closePanel(ctx);
          compose(original: clone(p)..remove('id'));
        }, icon: I.copy),
      ],
      if (d.values.where((v) => v != 'deleted').length > 1 &&
          app.can('publish')) ...[
        s8,
        btn(
          tr('حذف جميع النسخ', 'Delete all copies'),
          () => change(d.keys.toList(), 'deleted'),
          danger: true,
        ),
      ],
    ]);
  }, width: 540);
}

class Calendar extends StatefulWidget {
  const Calendar({super.key});
  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  DateTime selected = DateTime.now();
  void move(int delta) => setState(
    () => selected = DateTime(selected.year, selected.month + delta, 1),
  );
  List<RowData> onDay(DateTime d) => app.posts
      .where(
        (p) =>
            statusOf(p) != 'deleted' &&
            DateUtils.isSameDay(d, DateTime.parse(p['date'])),
      )
      .toList();
  @override
  Widget build(BuildContext context) {
    final month = DateTime(selected.year, selected.month);
    final begin = month.subtract(Duration(days: month.weekday % 7));
    final list = onDay(selected);
    return vlist([
      box(
        vlist([
          Row(
            children: [
              ib(
                I.chevronRight,
                tr('السابق', 'Previous'),
                () => move(app.english ? 1 : -1),
              ),
              Expanded(
                child: tx(
                  dateLabel(month.toIso8601String(), 'MMMM yyyy'),
                  align: TextAlign.center,
                  size: 17,
                  weight: bold,
                ),
              ),
              ib(
                I.chevronLeft,
                tr('التالي', 'Next'),
                () => move(app.english ? -1 : 1),
              ),
              link(
                tr('اليوم', 'Today'),
                () => setState(() => selected = DateTime.now()),
              ),
            ],
          ),
          gap,
          Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: sub(
                      dateLabel(
                        begin.add(Duration(days: i)).toIso8601String(),
                        'EEE',
                      ),
                    ),
                  ),
                ),
            ],
          ),
          s8,
          for (int week = 0; week < 6; week++)
            Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Expanded(
                    child: day(
                      DateTime(
                        begin.year,
                        begin.month,
                        begin.day + week * 7 + i,
                      ),
                    ),
                  ),
              ],
            ),
        ]),
        pad: 10,
      ),
      gap,
      titleRow(
        dateLabel(selected.toIso8601String(), 'EEEE، d MMMM'),
        end: app.can('write')
            ? link(tr('إضافة موعد', 'Add post'), () => compose(date: selected))
            : null,
      ),
      if (list.isEmpty)
        emptyState(
          I.calendarDays,
          tr('لا منشورات في هذا اليوم', 'No posts on this day'),
          tr(
            'حدّد تاريخًا آخر لعرض المنشورات',
            'Choose another day to see posts',
          ),
        )
      else
        separated(list.map((p) => postRow(p))),
    ]);
  }

  Widget day(DateTime d) {
    final match = DateUtils.isSameDay(d, selected), list = onDay(d);
    return tap(
      Container(
        height: 54,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: match ? brand : null,
          border: DateUtils.isSameDay(d, DateTime.now())
              ? Border.all(color: brand)
              : null,
          borderRadius: rad(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            tx(
              '${d.day}',
              color: match
                  ? paper
                  : d.month == selected.month
                  ? ink
                  : muted.withValues(alpha: .55),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final p in list.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Icon(
                        Icons.circle,
                        size: 5,
                        color: match
                            ? paper
                            : statusOf(p) == 'scheduled'
                            ? gold
                            : brand,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      () => setState(() => selected = d),
    );
  }
}
