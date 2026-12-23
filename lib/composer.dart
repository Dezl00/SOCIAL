part of 'main.dart';

Future<void> compose({
  RowData? original,
  DateTime? date,
  String? liveId,
  String? asset,
}) async {
  await nav.currentState!.push(
    MaterialPageRoute(
      builder: (_) => ListenableBuilder(
        listenable: app,
        builder: (_, _) =>
            Compose(original: original, day: date, live: liveId, asset: asset),
      ),
    ),
  );
}

class Compose extends StatefulWidget {
  const Compose({super.key, this.original, this.day, this.live, this.asset});
  final RowData? original;
  final DateTime? day;
  final String? live, asset;
  @override
  State<Compose> createState() => _ComposeState();
}

class _ComposeState extends State<Compose> {
  final text = TextEditingController();
  final versions = <String, String>{};
  Set<String> ids = {};
  String? image, preview;
  DateTime? due;
  bool dirty = false, saving = false;
  List<RowData> get accounts =>
      app.list('accounts').where((a) => a['active'] == true).toList();
  @override
  void initState() {
    super.initState();
    final p = widget.original;
    ids = accounts
        .map((a) => a['id'] as String)
        .where(
          (k) => p == null || p['dest'][k] != null && p['dest'][k] != 'deleted',
        )
        .toSet();
    image = p?['asset'] ?? widget.asset;
    if (p != null) {
      versions.addAll((p['versions'] as Map).cast<String, String>());
      text.text = versions[widget.live] ?? translated(p, 'text');
      if (statusOf(p) == 'scheduled') due = DateTime.parse(p['date']);
    }
    final day = widget.day;
    if (day != null) due = DateTime(day.year, day.month, day.day, 18);
    preview = widget.live ?? ids.firstOrNull;
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void edit(VoidCallback fn) {
    setState(fn);
    dirty = true;
  }

  void warn(String s) {
    toast(s);
  }

  Future<void> save(String state) async {
    if (saving || app.working) return;
    if (app.pendingId.isNotEmpty && app.pendingId != app.w['id']) {
      warn(
        tr(
          'زامن تغييرات المساحة السابقة أولًا',
          'Sync the other workspace first',
        ),
      );
      return;
    }
    final isLive = widget.live != null;
    final publish = state != 'draft';
    final caption = text.text.trim();
    if (caption.isEmpty) {
      warn(tr('أضف نص المنشور أولًا', 'Add your post text first'));
      return;
    }
    if (!isLive && publish) {
      if (ids.isEmpty) {
        warn(
          tr(
            'اختر حسابًا واحدًا على الأقل أو احفظ مسودة',
            'Select an account or save a draft',
          ),
        );
        return;
      }
      if (!app.demo) {
        if (state != 'live' && state != 'scheduled') {
          warn(
            tr(
              'المراجعة غير متاحة بعد للحسابات المتصلة',
              'Review is not available for live accounts yet',
            ),
          );
          return;
        }
        if (state == 'scheduled' &&
            (due == null ||
                !due!.isAfter(DateTime.now().add(const Duration(minutes: 10))))) {
          warn(
            tr(
              'اختر موعدًا بعد 10 دقائق على الأقل',
              'Select a time at least 10 minutes from now',
            ),
          );
          return;
        }
        final ok = await app.call('publish', {
          'text': caption,
          'accountIds': ids,
          if (state == 'scheduled' && due != null)
            'scheduledTime': due!.toUtc().toIso8601String(),
        });
        if (ok && mounted) {
          Navigator.pop(context);
          app.go(1);
          toast(
            state == 'scheduled'
                ? tr('تمت جدولة المنشور بنجاح', 'Post scheduled successfully')
                : tr('تم النشر بنجاح', 'Published successfully'),
          );
        }
        return;
      }
      if (ids.any((id) => app.account(id)['type'] == 'instagram') &&
          image == null) {
        warn(tr('إنستجرام يحتاج صورة', 'Instagram needs a photo'));
        return;
      }
      for (final id in ids) {
        final type = app.account(id)['type'];
        if ((versions[id] ?? caption).characters.length >
            (type == 'x'
                ? 280
                : type == 'instagram'
                ? 2200
                : 10000)) {
          warn(
            tr(
              'اختصر النص لمنصة ${platformName(type)}',
              'Shorten the text for ${platformName(type)}',
            ),
          );
          return;
        }
      }
      if (state == 'scheduled' &&
          (due == null || !due!.isAfter(DateTime.now()))) {
        warn(tr('اختر موعدًا في المستقبل', 'Select a future time'));
        return;
      }
    }
    if (isLive) {
      widget.original!['versions'][widget.live] = caption;
      app.changed();
    } else {
      final original = widget.original;
      if (state == 'live' && app.offline) state = 'queued';
      final d = <String, dynamic>{
        if (ids.isEmpty) 'local': state,
        for (final id in ids) id: state,
      };
      if (original != null && original['id'] != null) {
        for (final id in original['dest'].keys) {
          if (original['dest'][id] == 'deleted') d[id] = 'deleted';
        }
      }
      final row = <String, dynamic>{
        'id': original?['id'] ?? uid(),
        'text': caption,
        'dest': d,
        'versions': {
          for (final k in versions.keys)
            if (ids.contains(k)) k: versions[k],
        },
        'asset': image,
        'date': (state == 'scheduled' ? due! : DateTime.now())
            .toIso8601String(),
      };
      final k = app.posts.indexWhere((e) => e['id'] == row['id']);
      if (k < 0) {
        app.posts.insert(0, row);
      } else {
        app.posts[k] = row;
      }
      if (state == 'review')
        app.list('events').insert(0, {
          'ar': 'منشور ينتظر الاعتماد',
          'en': 'A post needs approval',
          'date': row['date'],
          'page': 1,
        });
      saving = true;
      await app.draftsChanged();
    }
    if (!mounted) return;
    Navigator.pop(context);
    app.go(1);
    toast(
      isLive
          ? tr('تم تحديث النسخة التجريبية', 'Demo copy updated')
          : state == 'draft'
          ? tr('تم حفظ المسودة محليًا', 'Draft saved locally')
          : tr(
              'محاكاة • ${stateName(state)}',
              'Simulation • ${stateName(state)}',
            ),
    );
  }

  Future<void> chooseTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 3),
      initialDate: due != null && due!.isAfter(now) ? due : now,
    );
    if (date == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        due ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (t != null)
      edit(
        () => due = DateTime(date.year, date.month, date.day, t.hour, t.minute),
      );
  }

  void customize(String id) {
    var v = versions[id] ?? text.text;
    panel(
      tr('تخصيص النص', 'Customize text'),
      (ctx, _) => vlist([
        input(
          platformName(app.account(id)['type']),
          initial: v,
          lines: 5,
          change: (s) => v = s,
        ),
        gap,
        btn(tr('حفظ', 'Save'), () {
          edit(() {
            if (v.trim().isEmpty || v.trim() == text.text) {
              versions.remove(id);
            } else {
              versions[id] = v.trim();
            }
          });
          closePanel(ctx);
        }, primary: true),
        s8,
        link(tr('استخدام النص الأصلي', 'Use shared text'), () {
          edit(() => versions.remove(id));
          closePanel(ctx);
        }),
      ]),
    );
  }

  Widget previewCard() {
    final id = preview;
    final copy = widget.live != null ? text.text : versions[id] ?? text.text;
    return box(
      vlist([
        titleRow(
          tr('معاينة', 'Preview'),
          end: app.demo ? band(tr('تجريبي', 'Demo'), gold, dot: false) : null,
        ),
        gap,
        if (id != null) ...[
          strip([
            for (final k in ids.where(
              (k) => widget.live == null || widget.live == k,
            ))
              choice(
                platformName(app.account(k)['type']),
                k == id,
                () => setState(() => preview = k),
                before: social(k, size: 15),
              ),
          ]),
          gap,
        ],
        Row(
          children: [
            avatar(app.w['name']),
            sp,
            Expanded(
              child: vlist([
                tx(app.w['name'], weight: bold),
                sub(
                  id == null ? tr('مسودة', 'Draft') : app.account(id)['name'],
                ),
              ]),
            ),
          ],
        ),
        gap,
        if (image != null) ...[
          AspectRatio(
            aspectRatio: id != null && app.account(id)['type'] == 'instagram'
                ? 1
                : 1.6,
            child: photo(image),
          ),
          gap,
        ],
        tx(
          copy.trim().isEmpty
              ? tr('سيظهر نص منشورك هنا', 'Your caption appears here')
              : copy,
          color: copy.trim().isEmpty ? muted : ink,
        ),
        if (id != null && widget.live == null) ...[
          gap,
          link(
            tr('تخصيص لهذه المنصة', 'Customize for channel'),
            () => customize(id),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 880;
    final live = widget.live != null;
    final form = vlist([
      if (!live) ...[
        tx(tr('حسابات النشر', 'Publish to'), weight: bold, size: 16),
        s8,
        if (accounts.isEmpty)
          hint(
            tr(
              'لا يوجد حساب متصل. يمكنك حفظ مسودة.',
              'No account connected. You can still save a draft.',
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in accounts)
                choice(
                  a['name'],
                  ids.contains(a['id']),
                  () => edit(() {
                    if (!ids.remove(a['id'])) ids.add(a['id']);
                    preview = ids.firstOrNull;
                  }),
                  before: social(a['id']),
                ),
            ],
          ),
        gap,
      ],
      tx(tr('نص المنشور', 'Post text'), weight: bold, size: 16),
      s8,
      input(
        tr('ماذا تريد أن تشارك؟', 'What would you like to share?'),
        controller: text,
        lines: 6,
        limit: 10000,
        change: (_) => edit(() {}),
      ),
      if (!live) ...[
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            btn(
              tr('رفع صورة', 'Add photo'),
              () async {
                final id = await upload();
                if (id != null && mounted) edit(() => image = id);
              },
              icon: I.imagePlus,
              small: true,
            ),
            btn(
              tr('المكتبة', 'Library'),
              () async {
                final res = await panel<String>(
                  sections[5],
                  (ctx, _) => mediaGrid(
                    app.list('media'),
                    (m) => Navigator.pop(ctx, m['id']),
                  ),
                );
                if (res != null) edit(() => image = res);
              },
              icon: I.images,
              small: true,
            ),
            if (image != null)
              ib(
                I.trash2,
                tr('إزالة', 'Remove'),
                () => edit(() => image = null),
                c: red,
              ),
          ],
        ),
        gap,
        if (app.can('publish') && accounts.isNotEmpty) ...[
          box(
            tile(
              I.calendarClock,
              due == null
                  ? tr('جدولة لوقت لاحق', 'Schedule for later')
                  : dateLabel(due!.toIso8601String()),
              chooseTime,
              end: due == null
                  ? null
                  : ib(
                      I.x,
                      tr('إلغاء الجدولة', 'Clear schedule'),
                      () => edit(() => due = null),
                    ),
            ),
            pad: 5,
          ),
          gap,
        ],
        if (app.demo)
          hint(
            tr(
              'هذه معاينة محلية. لن يتم النشر على الشبكات.',
              'Local demo. No post will be sent.',
            ),
          ),
      ],
      if (!wide) ...[gap, previewCard()],
      gap,
      if (live)
        btn(
          tr('حفظ تعديل النص', 'Save caption'),
          () => save('live'),
          primary: true,
        )
      else ...[
        if (accounts.isNotEmpty) ...[
          if (app.can('publish'))
            btn(
              due == null
                  ? tr('نشر الآن', 'Publish now')
                  : tr('تأكيد الجدولة', 'Schedule post'),
              () => save(due == null ? 'live' : 'scheduled'),
              icon: I.send,
              primary: true,
            ),
          s8,
          btn(
            tr('إرسال للمراجعة', 'Submit for review'),
            () => save('review'),
            primary: !app.can('publish'),
            icon: I.clipboardCheck,
          ),
          s8,
        ],
        btn(
          tr('حفظ كمسودة', 'Save draft'),
          () => save('draft'),
          icon: I.filePenLine,
          primary: accounts.isEmpty,
        ),
      ],
    ]);
    Future<void> back() async {
      if (!dirty ||
          await confirm(
            tr('تجاهل التعديلات؟', 'Discard changes?'),
            tr('لم تحفظ تعديلاتك بعد.', 'You have unsaved changes.'),
          )) {
        if (context.mounted) Navigator.pop(context);
      }
    }

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (did, _) {
        if (!did) back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: ListView(
                padding: EdgeInsets.all(wide ? 32 : 18),
                children: [
                  titleRow(
                    widget.original?['id'] == null
                        ? tr('منشور جديد', 'New post')
                        : tr('تعديل المنشور', 'Edit post'),
                    size: 23,
                    end: ib(I.x, tr('إغلاق', 'Close'), back),
                  ),
                  gap,
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: form),
                        const SizedBox(width: 34),
                        Expanded(flex: 5, child: previewCard()),
                      ],
                    )
                  else
                    form,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<String?> upload() async {
  if (app.working || app.pendingId.isNotEmpty && app.pendingId != app.w['id']) {
    toast(tr('انتظر المزامنة', 'Wait for sync'));
    return null;
  }
  final file = (await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    withData: true,
  ))?.files.firstOrNull;
  if (file == null || file.bytes == null) return null;
  final items = app.list('media');
  if (file.size > 1600000 ||
      items.fold<int>(0, (n, m) => n + m['src'].length as int) +
              file.size * 1.34 >
          3900000) {
    toast(
      tr(
        'جرّب صورة أصغر. حد الصورة 1.6 ميجا والمكتبة المحلية نحو 3 ميجا.',
        'Use a smaller image. 1.6 MB per image and about 3 MB per local library.',
      ),
    );
    return null;
  }
  final id = uid();
  final ext = file.extension?.toLowerCase();
  items.insert(0, {
    'id': id,
    'name': file.name,
    'folder': '',
    'src':
        'data:image/${ext == 'jpg' ? 'jpeg' : ext};base64,${base64Encode(file.bytes!)}',
  });
  await app.draftsChanged();
  return id;
}

Widget mediaGrid(List<RowData> media, ValueChanged<RowData> pick) =>
    media.isEmpty
    ? emptyState(
        I.images,
        tr('المكتبة فارغة', 'No media'),
        tr('ارفع صورة من جهازك', 'Upload a photo from your device'),
      )
    : LayoutBuilder(
        builder: (ctx, b) => GridView.extent(
          maxCrossAxisExtent: 260,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: [
            for (final m in media)
              tap(
                vlist([
                  Expanded(child: photo(m['id'])),
                  s8,
                  tx(m['name'], max: 1, size: 13),
                ]),
                () => pick(m),
              ),
          ],
        ),
      );

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String folder = '*';
  @override
  Widget build(BuildContext context) {
    final media = app.list('media');
    final dirs = media.map((m) => m['folder'] as String).toSet();
    if (!dirs.contains(folder)) folder = '*';
    return vlist([
      if (app.can('write'))
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: btn(
            tr('رفع صورة', 'Upload photo'),
            upload,
            primary: true,
            icon: I.imagePlus,
          ),
        ),
      gap,
      strip([
        for (final d in {'*', ...dirs})
          choice(
            d == '*'
                ? tr('الكل', 'All')
                : d == ''
                ? tr('بدون مجلد', 'Unfiled')
                : d,
            d == folder,
            () => setState(() => folder = d),
          ),
      ]),
      gap,
      mediaGrid(
        media.where((m) => folder == '*' || folder == m['folder']).toList(),
        (m) {
          var f = m['folder'] as String;
          panel(
            m['name'],
            (ctx, _) => vlist([
              photo(m['id'], height: 220),
              gap,
              if (app.can('write')) ...[
                input(
                  tr('مجلد المشروع', 'Project folder'),
                  initial: f,
                  change: (s) => f = s,
                ),
                s8,
                btn(tr('حفظ المجلد', 'Save folder'), () {
                  m['folder'] = f.trim();
                  app.draftsChanged();
                  closePanel(ctx);
                }),
                gap,
                btn(tr('إنشاء منشور', 'Create post'), () {
                  closePanel(ctx);
                  compose(asset: m['id']);
                }, primary: true),
                gap,
                btn(tr('حذف الصورة', 'Delete photo'), () async {
                  if (app.posts.any((p) => p['asset'] == m['id'])) {
                    closePanel(ctx);
                    toast(
                      tr('الصورة مستخدمة في منشور', 'This image is in use'),
                    );
                    return;
                  }
                  if (await confirm(
                    tr('حذف الصورة؟', 'Delete photo?'),
                    m['name'],
                  )) {
                    media.remove(m);
                    app.draftsChanged();
                    closePanel(ctx);
                  }
                }, danger: true),
              ],
            ]),
          );
        },
      ),
    ]);
  }
}
