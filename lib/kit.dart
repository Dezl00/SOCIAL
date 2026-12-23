part of 'main.dart';

typedef I = LucideIcons;
Color get paper => app.dark ? Colors.black : Colors.white;
Color get ink => app.dark ? const Color(0xfff4f7fa) : const Color(0xff142132);
Color get muted => app.dark ? const Color(0xffa7b2bf) : const Color(0xff637083);
Color get line => app.dark ? const Color(0xff292e33) : const Color(0xffe3e7eb);
Color get brand => app.dark ? const Color(0xff5cdfba) : const Color(0xff00765e);
Color get red => app.dark ? const Color(0xffff8389) : const Color(0xffc43646);
Color get gold => app.dark ? const Color(0xffffc451) : const Color(0xff946000);
Color get blue => app.dark ? const Color(0xff89b7ff) : const Color(0xff3163d8);
Color get purple =>
    app.dark ? const Color(0xffbca5ff) : const Color(0xff7951cc);
Color tint(Color c) => c.withValues(alpha: app.dark ? .17 : .085);
BorderRadius rad([double n = 14]) => BorderRadius.circular(n);
const gap = SizedBox(height: 16);
const sp = SizedBox(width: 10);
const s8 = SizedBox(height: 8);
const bold = FontWeight.w600;
const heavy = FontWeight.w700;
ThemeData theme() {
  final b = app.dark ? Brightness.dark : Brightness.light;
  final border = OutlineInputBorder(
    borderRadius: rad(12),
    borderSide: BorderSide(color: line),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Plex',
    brightness: b,
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: b).copyWith(
      primary: brand,
      onPrimary: paper,
      surface: paper,
      onSurface: ink,
      outline: line,
      surfaceTint: Colors.transparent,
      shadow: Colors.transparent,
    ),
    shadowColor: Colors.transparent,
    scaffoldBackgroundColor: paper,
    dividerColor: line,
    splashFactory: NoSplash.splashFactory,
    hoverColor: tint(brand),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: brand,
      selectionColor: tint(brand),
    ),
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: border,
      border: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: brand, width: 1.4),
      ),
      hintStyle: TextStyle(color: muted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: rad(20),
        side: BorderSide(color: line),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(elevation: 0),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: paper,
      elevation: 0,
    ),
    iconTheme: IconThemeData(color: ink, size: 20),
  );
}

Widget tx(
  String s, {
  double size = 14,
  FontWeight? weight,
  Color? color,
  int? max,
  TextAlign? align,
  TextDirection? dir,
}) => Text(
  s,
  style: TextStyle(
    fontFamily: 'Plex',
    fontSize: size,
    height: 1.5,
    fontWeight: weight ?? FontWeight.w500,
    color: color ?? ink,
  ),
  maxLines: max,
  textAlign: align,
  textDirection: dir,
  overflow: max == null ? null : TextOverflow.ellipsis,
);
Widget sub(String s, {int? max}) =>
    tx(s, size: 12.5, color: muted, weight: FontWeight.w400, max: max);
Widget box(
  Widget child, {
  double pad = 18,
  double radius = 16,
  Color? border,
  Color? fill,
}) => Container(
  padding: EdgeInsets.all(pad),
  decoration: BoxDecoration(
    borderRadius: rad(radius),
    border: Border.all(color: border ?? line),
    color: fill,
  ),
  child: child,
);
Widget tap(
  Widget child,
  VoidCallback? action, {
  double radius = 12,
  String? label,
}) => Semantics(
  button: true,
  label: label,
  child: Material(
    type: MaterialType.transparency,
    child: InkWell(borderRadius: rad(radius), onTap: action, child: child),
  ),
);
Widget btn(
  String title,
  VoidCallback? action, {
  IconData? icon,
  bool primary = false,
  bool danger = false,
  bool full = false,
  bool small = false,
}) {
  final c = action == null
      ? muted
      : danger
      ? red
      : primary
      ? paper
      : ink;
  final bg = action == null
      ? tint(muted)
      : primary
      ? brand
      : null;
  return tap(
    Container(
      height: small ? 36 : 46,
      alignment: full ? Alignment.center : null,
      padding: EdgeInsets.symmetric(horizontal: small ? 12 : 17),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: rad(12),
        border: primary ? null : Border.all(color: danger ? tint(red) : line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: small ? 16 : 19, color: c),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: tx(
              title,
              weight: bold,
              color: c,
              size: small ? 13 : 14,
              max: 1,
            ),
          ),
        ],
      ),
    ),
    action,
  );
}

Widget link(String s, VoidCallback? f, {Color? color}) => tap(
  Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
    child: tx(s, size: 13, color: color ?? brand, weight: bold),
  ),
  f,
);
Widget ib(
  IconData i,
  String label,
  VoidCallback? f, {
  Color? c,
  bool outlined = false,
  double size = 20,
}) => IconButton(
  tooltip: label,
  onPressed: f,
  style: IconButton.styleFrom(
    shape: RoundedRectangleBorder(
      borderRadius: rad(12),
      side: outlined ? BorderSide(color: line) : BorderSide.none,
    ),
    minimumSize: const Size(41, 41),
  ),
  icon: Icon(i, size: size, color: c ?? ink),
);
Widget tile(
  IconData icon,
  String title,
  VoidCallback? f, {
  String? desc,
  Widget? end,
  Color? color,
  Widget? start,
}) => tap(
  Padding(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
    child: Row(
      children: [
        start ?? Icon(icon, size: 21, color: color ?? muted),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tx(title, color: color),
              if (desc != null) sub(desc),
            ],
          ),
        ),
        if (end != null)
          end
        else if (f != null)
          Icon(
            app.english ? I.chevronRight : I.chevronLeft,
            size: 17,
            color: muted,
          ),
      ],
    ),
  ),
  f,
);
Widget band(String s, Color c, {bool dot = true}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  decoration: BoxDecoration(color: tint(c), borderRadius: rad(20)),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (dot) ...[
        Icon(Icons.circle, color: c, size: 6),
        const SizedBox(width: 5),
      ],
      tx(s, size: 11.5, weight: bold, color: c),
    ],
  ),
);
String stateName(String s) => switch (s) {
  'live' => tr('منشور', 'Published'),
  'scheduled' => tr('مجدول', 'Scheduled'),
  'queued' => tr('بانتظار الاتصال', 'Queued'),
  'failed' => tr('تعذّر النشر', 'Failed'),
  'review' => tr('قيد المراجعة', 'In review'),
  'draft' => tr('مسودة', 'Draft'),
  'deleted' => tr('محذوف', 'Deleted'),
  _ => tr('الكل', 'All'),
};
Widget status(String s) => band(stateName(s), switch (s) {
  'live' => brand,
  'scheduled' => gold,
  'review' => purple,
  'queued' => blue,
  'failed' || 'deleted' => red,
  _ => muted,
});
String platformName(String key) => switch (key) {
  'instagram' => tr('إنستجرام', 'Instagram'),
  'facebook' => tr('فيسبوك', 'Facebook'),
  'x' => 'X',
  _ => tr('محلي', 'Local'),
};
Widget social(String id, {double size = 18}) {
  final p = app.account(id)['type'];
  if (p == 'local') return Icon(I.fileText, size: size);
  return FaIcon(
    switch (p) {
      'instagram' => FontAwesomeIcons.instagram,
      'facebook' => FontAwesomeIcons.facebook,
      _ => FontAwesomeIcons.xTwitter,
    },
    size: size,
    color: switch (p) {
      'instagram' => const Color(0xffe53b72),
      'facebook' => const Color(0xff1877f2),
      _ => ink,
    },
  );
}

Widget networks(Iterable ids) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    for (final id in ids.take(4))
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 7),
        child: social(id, size: 16),
      ),
    if (ids.length > 4) sub('+${ids.length - 4}'),
  ],
);
Widget avatar(String n, {int index = 0, double size = 40}) {
  final c = [brand, blue, purple, gold][index % 4];
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: tint(c)),
    child: tx(
      n
          .trim()
          .split(' ')
          .where((e) => e.isNotEmpty)
          .take(2)
          .map((e) => e.characters.first)
          .join(' '),
      weight: bold,
      size: size * .34,
      color: c,
      max: 1,
    ),
  );
}

Widget photo(String? id, {double? width, double? height, double radius = 11}) {
  final m = app.list('media').where((e) => e['id'] == id).firstOrNull;
  final src = m?['src'] as String?;
  final empty = Container(
    color: tint(muted),
    alignment: Alignment.center,
    child: Icon(I.image, size: 22, color: muted),
  );
  final px = width != null && width.isFinite && width < 180 ? 320 : 960;
  return ClipRRect(
    borderRadius: rad(radius),
    child: SizedBox(
      width: width,
      height: height,
      child: src == null
          ? empty
          : Image(
              image: ResizeImage.resizeIfNeeded(
                px,
                null,
                src.startsWith('assets/')
                    ? AssetImage(src)
                    : MemoryImage(base64Decode(src.split(',').last))
                          as ImageProvider,
              ),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => empty,
            ),
    ),
  );
}

Widget titleRow(String t, {Widget? end, double size = 17}) => Row(
  children: [
    Expanded(
      child: tx(t, size: size, weight: heavy),
    ),
    ?end,
  ],
);
Widget vlist(List<Widget> children, {double gap = 0}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (int i = 0; i < children.length; i++) ...[
      if (i > 0 && gap > 0) SizedBox(height: gap),
      children[i],
    ],
  ],
);
Widget separated(Iterable<Widget> children) => vlist([
  for (final (i, c) in children.indexed) ...[
    if (i > 0) Divider(height: 1, color: line),
    c,
  ],
]);
Widget strip(List<Widget> children) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (final c in children)
        Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: c),
    ],
  ),
);
Widget choice(
  String text,
  bool selected,
  VoidCallback action, {
  Widget? before,
}) => tap(
  box(
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (before != null) ...[before, sp],
        tx(
          text,
          weight: selected ? bold : FontWeight.w500,
          size: 13,
          color: selected ? brand : muted,
        ),
      ],
    ),
    pad: 10,
    radius: 11,
    border: selected ? brand : line,
    fill: selected ? tint(brand) : null,
  ),
  action,
);
Widget input(
  String hint, {
  TextEditingController? controller,
  ValueChanged<String>? change,
  IconData? icon,
  int lines = 1,
  int? limit,
  TextInputType? type,
  TextDirection? dir,
  ValueChanged<String>? submit,
  String? initial,
  bool auto = false,
}) => TextFormField(
  initialValue: initial,
  controller: controller,
  autofocus: auto,
  onChanged: change,
  onFieldSubmitted: submit,
  textDirection: dir,
  keyboardType: type,
  maxLines: lines,
  maxLength: limit,
  style: TextStyle(fontSize: 15, color: ink, height: 1.6),
  decoration: InputDecoration(
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, color: muted, size: 18),
  ),
);
Widget emptyState(IconData icon, String title, String info, {Widget? action}) =>
    Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 38),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: brand),
            gap,
            tx(title, weight: bold, size: 16, align: TextAlign.center),
            s8,
            tx(info, color: muted, align: TextAlign.center, size: 13),
            if (action != null) ...[gap, action],
          ],
        ),
      ),
    );
Widget hint(String msg, {IconData icon = I.info, Color? color}) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Icon(icon, size: 16, color: color ?? muted),
    ),
    sp,
    Expanded(child: tx(msg, color: color ?? muted, size: 13)),
  ],
);
Future<T?> panel<T>(
  String title,
  Widget Function(BuildContext, StateSetter) body, {
  double width = 490,
  bool dismiss = true,
}) => showDialog<T>(
  context: nav.currentContext!,
  barrierDismissible: dismiss,
  barrierColor: Colors.black.withValues(alpha: .32),
  builder: (ctx) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            titleRow(
              title,
              end: ib(I.x, tr('إغلاق', 'Close'), () => Navigator.pop(ctx)),
              size: 19,
            ),
            gap,
            Flexible(
              child: SingleChildScrollView(
                child: StatefulBuilder(builder: body),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
Future<bool> confirm(
  String title,
  String message, {
  String? yes,
  bool danger = true,
}) async =>
    await panel<bool>(
      title,
      (ctx, _) => vlist([
        tx(message, color: muted),
        gap,
        btn(
          yes ?? tr('تأكيد', 'Confirm'),
          () => Navigator.pop(ctx, true),
          danger: danger,
          primary: !danger,
          full: true,
        ),
      ]),
    ) ??
    false;
void closePanel(BuildContext c) {
  if (c.mounted) Navigator.pop(c);
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  )..repeat(reverse: true);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: a,
    builder: (_, _) => box(
      vlist([
        for (double w in [1, .78, .45])
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: w,
              child: Container(
                height: 12,
                decoration: BoxDecoration(
                  borderRadius: rad(6),
                  gradient: LinearGradient(
                    begin: Alignment(-1 + a.value, 0),
                    end: Alignment(a.value, 0),
                    colors: [
                      .07,
                      .16,
                      .07,
                    ].map((v) => muted.withValues(alpha: v)).toList(),
                  ),
                ),
              ),
            ),
          ),
      ], gap: 13),
    ),
  );
}
