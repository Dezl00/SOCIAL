part of 'main.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key, this.report = false});
  final bool report;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int span = 7;
  int? at;
  static const data = [
    [20, 44, 34, 54, 46, 72, 81],
    [44, 26, 50, 36, 68, 56, 72],
    [30, 12, 20, 16, 24, 18, 30],
  ];
  Widget metric(
    String label,
    String value,
    IconData icon,
    Color c,
    String? rise,
    int page,
  ) => tap(
    box(
      vlist([
        Row(
          children: [
            Icon(icon, color: c, size: 18),
            const SizedBox(width: 8),
            Expanded(child: tx(label, max: 1, size: 13, color: muted)),
          ],
        ),
        s8,
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: tx(
                  value,
                  size: 26,
                  weight: heavy,
                  dir: TextDirection.ltr,
                ),
              ),
            ),
            if (rise != null &&
                MediaQuery.sizeOf(nav.currentContext!).width >= 420)
              band('↗ $rise%', brand, dot: false),
          ],
        ),
      ]),
      pad: 16,
    ),
    () => app.go(page),
  );
  Widget chart() {
    final spanLabel = tr('آخر $span أيام', 'Last $span days');
    final mult = span == 7 ? 1 : 4;
    final selection = at;
    return box(
      vlist([
        titleRow(
          tr('أداء الحسابات', 'Account activity'),
          end: link(tr(span == 7 ? spanLabel : 'آخر 30 يوم', spanLabel), () {
            setState(() {
              span = span == 7 ? 30 : 7;
              at = null;
            });
          }),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final (i, p) in platforms.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 9, color: [brand, blue, purple][i]),
                  const SizedBox(width: 6),
                  sub(platformName(p)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 22),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              SizedBox(
                height: 154,
                width: 34,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 4; i >= 0; i--)
                      tx(
                        i == 0 ? '0' : '${mult * i * 2}k',
                        size: 11,
                        color: muted,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, b) => GestureDetector(
                    onTapDown: (d) => setState(() {
                      final n = (6 * d.localPosition.dx / b.maxWidth)
                          .round()
                          .clamp(0, 6);
                      at = at == n ? null : n;
                    }),
                    child: CustomPaint(
                      size: Size(b.maxWidth, 148),
                      painter: Plot(
                        data,
                        [brand, blue, purple],
                        line,
                        selection,
                        paper,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        s8,
        Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.only(left: 27),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (
                  int i = 0;
                  i < 7;
                  i += MediaQuery.sizeOf(context).width < 430 ? 2 : 1
                )
                  tx(
                    dateLabel(
                      DateTime.now()
                          .subtract(
                            Duration(days: ((6 - i) * (span - 1) / 6).round()),
                          )
                          .toIso8601String(),
                      'd MMM',
                    ),
                    size: 10.5,
                    color: muted,
                  ),
              ],
            ),
          ),
        ),
        if (selection != null) ...[
          gap,
          Wrap(
            spacing: 18,
            children: [
              for (final (i, k) in platforms.indexed)
                tx(
                  '${platformName(k)}  ${data[i][selection] * 80 * mult}',
                  color: [brand, blue, purple][i],
                  size: 12,
                ),
            ],
          ),
        ],
      ]),
    );
  }

  Widget upcoming(RowData post) => box(
    vlist([
      titleRow(tr('المنشور القادم', 'Next post'), end: status('scheduled')),
      gap,
      tap(
        vlist([
          photo(post['asset'], height: 163),
          const SizedBox(height: 10),
          tx(translated(post, 'text'), max: 1, weight: bold),
          s8,
          Row(
            children: [
              Icon(I.clock3, size: 15, color: muted),
              const SizedBox(width: 5),
              Expanded(child: sub(dateLabel(post['date']), max: 1)),
              networks(post['dest'].keys),
            ],
          ),
        ]),
        () => postDetails(post),
      ),
    ]),
  );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, b) {
      final two = b.maxWidth > 800, small = b.maxWidth < 660;
      final sample = app.w['sample'] == true;
      final slots = app.posts.where((p) => statusOf(p) == 'scheduled').toList()
        ..sort((a, b) => a['date'].compareTo(b['date']));
      final live = app.posts.where((p) => statusOf(p) == 'live').length;
      final count = app.posts.where((p) => statusOf(p) == 'review').length;
      final nums = [
        if (sample) ...[
          metric(
            tr('إجمالي الوصول', 'Total reach'),
            span == 7 ? '48,250' : '186,730',
            I.radio,
            brand,
            '12.6',
            4,
          ),
          metric(
            tr('التفاعلات', 'Engagements'),
            span == 7 ? '3,842' : '14,080',
            I.heart,
            red,
            '8.4',
            4,
          ),
        ] else ...[
          metric(tr('المنشورة', 'Published'), '$live', I.send, brand, null, 1),
          metric(
            tr('للمراجعة', 'In review'),
            '$count',
            I.clipboardCheck,
            purple,
            null,
            1,
          ),
        ],
        metric(
          tr('المجدولة', 'Scheduled'),
          '${slots.length}',
          I.calendarClock,
          gold,
          null,
          2,
        ),
        metric(
          tr('غير المقروءة', 'Unread'),
          '${app.unread}',
          I.messageCircleMore,
          blue,
          null,
          3,
        ),
      ];
      final next = slots.isEmpty
          ? box(
              emptyState(
                I.calendarDays,
                tr('التقويم فارغ', 'Nothing scheduled'),
                tr(
                  'اختر موعدًا للمنشور القادم',
                  'Pick a date for your next post',
                ),
                action: btn(sections[2], () => app.go(2), small: true),
              ),
            )
          : upcoming(slots.first);
      final recent = box(
        vlist([
          titleRow(tr('أحدث المنشورات', 'Recent posts'), end: browseAll(1)),
          if (app.posts.isEmpty)
            emptyState(
              I.files,
              tr('لا توجد منشورات', 'No posts yet'),
              tr('أنشئ أول مسودة لك', 'Start with your first draft'),
            )
          else
            separated(app.posts.take(4).map((p) => postRow(p, compact: true))),
        ]),
      );
      final inbox = box(
        vlist([
          titleRow(sections[3], end: browseAll(3)),
          if (app.chats.isEmpty)
            emptyState(
              I.inbox,
              tr('الوارد فارغ', 'No messages'),
              tr(
                'ستظهر الرسائل والتعليقات هنا',
                'Messages and comments will appear here',
              ),
            )
          else
            separated(
              app.chats.take(4).map((c) => chatRow(c, () => conversation(c))),
            ),
        ]),
      );
      Widget pair(Widget a, Widget z) => two
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 8, child: a),
                const SizedBox(width: 18),
                Expanded(flex: 5, child: z),
              ],
            )
          : vlist([a, gap, z]);
      return vlist([
        if (!sample && !widget.report && app.list('accounts').isEmpty) ...[
          box(
            vlist([
              titleRow(tr('ابدأ بربط حساباتك', 'Connect your social accounts')),
              s8,
              sub(
                tr(
                  'راجع خطوات الربط والصلاحيات المطلوبة، أو ابدأ بكتابة مسودة.',
                  'Review provider permissions or start a draft.',
                ),
              ),
              gap,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: btn(sections[6], () => app.go(6), icon: I.link2),
              ),
            ]),
          ),
          gap,
        ],
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final n in nums)
              SizedBox(
                width: (b.maxWidth - (small ? 12 : 36)) / (small ? 2 : 4),
                child: n,
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (widget.report) ...[
          if (sample) ...[
            chart(),
            gap,
            box(
              vlist([
                titleRow(tr('الأداء حسب المنصة', 'Performance by channel')),
                gap,
                for (final (i, p) in platforms.indexed) ...[
                  Row(
                    children: [
                      social(p),
                      sp,
                      Expanded(child: tx(platformName(p))),
                      tx('${[23120, 18230, 6900][i] * (span == 7 ? 1 : 4)}'),
                    ],
                  ),
                  s8,
                  LinearProgressIndicator(
                    value: [.88, .68, .28][i],
                    borderRadius: rad(),
                    minHeight: 7,
                    color: [brand, blue, purple][i],
                    backgroundColor: line,
                  ),
                  gap,
                ],
                hint(
                  tr('أرقام توضيحية للمعاينة فقط', 'Illustrative metrics only'),
                ),
              ]),
            ),
          ] else
            emptyState(
              I.chartNoAxesCombined,
              tr('لا توجد إحصاءات بعد', 'No analytics yet'),
              tr(
                'تحتاج إلى حساب متصل وبيانات أداء فعلية.',
                'Connect an account to see performance data.',
              ),
            ),
        ] else ...[
          if (sample) ...[pair(chart(), next), const SizedBox(height: 18)],
          pair(recent, inbox),
        ],
      ]);
    },
  );
}

class Plot extends CustomPainter {
  Plot(this.data, this.colors, this.grid, this.point, this.bg);
  final List<List<int>> data;
  final List<Color> colors;
  final Color grid, bg;
  final int? point;
  @override
  void paint(Canvas canvas, Size s) {
    final pen = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = s.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), pen);
    }
    if (point != null) {
      final x = s.width * point! / 6;
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), pen);
    }
    for (final (j, a) in data.indexed) {
      Offset xy(int k) => Offset(s.width * k / 6, s.height * (1 - a[k] / 100));
      final path = Path()..moveTo(0, xy(0).dy);
      for (int i = 1; i < a.length; i++) {
        final l = xy(i - 1), r = xy(i);
        final x = (l.dx + r.dx) / 2;
        path.cubicTo(x, l.dy, x, r.dy, r.dx, r.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[j]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      final end = xy(point ?? 6);
      canvas.drawCircle(end, 4.3, Paint()..color = colors[j]);
      canvas.drawCircle(end, 2.2, Paint()..color = bg);
    }
  }

  @override
  bool shouldRepaint(Plot old) => point != old.point || bg != old.bg;
}
