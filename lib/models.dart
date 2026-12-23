import 'dart:convert';

typedef RowData = Map<String, dynamic>;
List<RowData> rows(Object? value) => (value as List? ?? []).cast<RowData>();
String uid() => DateTime.now().microsecondsSinceEpoch.toString();
RowData clone(RowData row) => jsonDecode(jsonEncode(row)) as RowData;
const platforms = ['instagram', 'facebook', 'x'];
const roles = ['owner', 'admin', 'editor', 'reviewer', 'support', 'viewer'];
const states = [
  'live',
  'scheduled',
  'review',
  'draft',
  'queued',
  'failed',
  'deleted',
];

bool allowed(String role, String op) => switch (op) {
  'team' || 'accounts' || 'workspace' => ['owner', 'admin'].contains(role),
  'write' => ['owner', 'admin', 'editor'].contains(role),
  'publish' => ['owner', 'admin', 'reviewer'].contains(role),
  'reply' => ['owner', 'admin', 'support'].contains(role),
  _ => false,
};

RowData space(String name, String person, String phone) => {
  'id': uid(),
  'name': name,
  'role': 'owner',
  'accounts': <RowData>[],
  'posts': <RowData>[],
  'chats': <RowData>[],
  'media': <RowData>[],
  'events': <RowData>[],
  'members': <RowData>[
    {'name': person, 'phone': phone, 'role': 'owner', 'pending': false},
  ],
};
List<RowData> demoSpaces() {
  final now = DateTime.now();
  String at(int days, int hour) =>
      DateTime(now.year, now.month, now.day + days, hour).toIso8601String();
  final a = space('مدار للمقاولات', 'عمر عادل', '+201000000000');
  a['sample'] = true;
  a['accounts'] = [
    for (final p in platforms)
      {
        'id': p,
        'type': p,
        'name': p == 'facebook' ? 'Madar Construction' : '@madar.build',
        'active': true,
      },
  ];
  a['media'] = [
    for (int n = 0; n < 6; n++)
      {
        'id': '$n',
        'src': 'assets/photos/$n.jpg',
        'name': [
          'Villa 24',
          'Interior',
          'Tower',
          'Blueprint',
          'Pool',
          'Studio',
        ][n],
        'folder': [
          'الفلل',
          'التشطيبات',
          'الأبراج',
          'التصميم',
          'الفلل',
          'التشطيبات',
        ][n],
      },
  ];
  RowData post(
    int n,
    String text,
    String english,
    String status,
    String date,
    List<String> dest,
    int index,
  ) => {
    'id': 'p$n',
    'text': text,
    'en': english,
    'date': date,
    'asset': '$index',
    'dest': {for (final p in dest) p: status},
    'versions': <String, dynamic>{},
  };
  a['posts'] = [
    post(
      1,
      'تسليم فيلا التجمع الخامس بعد اكتمال أعمال الواجهات والتشطيبات الخارجية.',
      'Handover of our Fifth Settlement villa with its finished façades.',
      'live',
      now.subtract(const Duration(hours: 2)).toIso8601String(),
      platforms,
      0,
    ),
    post(
      2,
      'لمسات أخيرة في مشروعنا السكني بالشيخ زايد',
      'Finishing touches at our Sheikh Zayed residence',
      'scheduled',
      at(1, 10),
      ['facebook', 'instagram'],
      1,
    ),
    post(
      3,
      'انطلاق المرحلة الثانية من أبراج العاصمة الإدارية',
      'Phase two begins at the New Capital towers',
      'review',
      at(1, 14),
      ['x', 'facebook'],
      2,
    ),
    post(
      4,
      'من المخطط إلى التنفيذ، تفاصيل تصنع الفارق',
      'From the drawing board to the building site',
      'draft',
      at(-1, 12),
      ['instagram'],
      3,
    ),
    post(
      5,
      'جولة في فيلا الساحل الشمالي',
      'Tour our North Coast villa',
      'scheduled',
      at(2, 18),
      platforms,
      4,
    ),
    post(
      6,
      'تصميم مساحات العمل الحديثة',
      'Contemporary office spaces',
      'live',
      at(-3, 19),
      ['instagram', 'facebook'],
      5,
    ),
    post(
      7,
      'تحديثات الأعمال الإنشائية لهذا الأسبوع',
      'Site progress this week',
      'failed',
      at(-5, 14),
      ['facebook'],
      2,
    ),
    post(
      8,
      'مراحل تأسيس المبنى',
      'Building foundations',
      'deleted',
      at(-6, 13),
      ['x'],
      3,
    ),
  ];
  RowData chat(
    String n,
    String name,
    String p,
    String body,
    String en,
    bool comment,
    bool unread,
    int age,
  ) => {
    'id': n,
    'name': name,
    'account': p,
    'comment': comment,
    'unread': unread,
    'done': false,
    'messages': [
      {
        'body': body,
        'en': en,
        'own': false,
        'at': now.subtract(Duration(minutes: age)).toIso8601String(),
      },
    ],
  };
  a['chats'] = [
    chat(
      'a',
      'سارة أحمد',
      'instagram',
      'ممكن تفاصيل تشطيب فيلا في التجمع؟',
      'Could you share details on villa finishing?',
      false,
      true,
      5,
    ),
    chat(
      'b',
      'محمد خالد',
      'facebook',
      'الشغل ممتاز، مدة التنفيذ كانت قد إيه؟',
      'Great work. How long did it take?',
      true,
      true,
      18,
    ),
    chat(
      'c',
      'نور حسن',
      'x',
      'هل بتنفذوا مشاريع خارج القاهرة؟',
      'Do you take projects outside Cairo?',
      false,
      true,
      42,
    ),
    chat(
      'd',
      'يوسف علي',
      'facebook',
      'شكرًا على سرعة الرد',
      'Thank you for your quick response.',
      false,
      false,
      90,
    ),
  ];
  a['members'].addAll([
    {
      'name': 'مريم سامي',
      'phone': '+201000000001',
      'role': 'editor',
      'pending': false,
    },
    {
      'name': 'أحمد علي',
      'phone': '+201000000002',
      'role': 'support',
      'pending': false,
    },
  ]);
  a['events'] = [
    {
      'ar': 'منشور جديد بانتظار مراجعتك',
      'en': 'A post is waiting for review',
      'date': at(0, 9),
      'page': 1,
    },
    {
      'ar': 'تعذّر نشر تحديث الأعمال على فيسبوك',
      'en': 'Facebook update failed',
      'date': at(-5, 14),
      'page': 1,
    },
  ];
  final b = space('خطوط للتصميم', 'عمر عادل', '+201000000000');
  b['id'] = 'design';
  return [a, b];
}

String statusOf(RowData post) {
  final values = (post['dest'] as Map).values;
  return [
    'failed',
    'queued',
    'review',
    'scheduled',
    'live',
    'draft',
    'deleted',
  ].firstWhere(values.contains, orElse: () => 'draft');
}

void tick(RowData workspace, DateTime now) {
  final active = rows(
    workspace['accounts'],
  ).where((a) => a['active'] == true).map((a) => a['id']).toSet();
  for (final post in rows(workspace['posts'])) {
    final due = !DateTime.parse(post['date']).isAfter(now);
    final destinations = post['dest'] as RowData;
    for (final id in destinations.keys.toList()) {
      final status = destinations[id];
      if (status == 'queued' || (status == 'scheduled' && due))
        destinations[id] = active.contains(id) ? 'live' : 'failed';
    }
  }
  for (final c in rows(workspace['chats'])) {
    for (final m in rows(c['messages'])) {
      if (m['pending'] == true && active.contains(c['account']))
        m['pending'] = false;
    }
  }
}

int pendingCount(RowData w) =>
    rows(w['posts']).where((e) => statusOf(e) == 'queued').length +
    rows(w['chats']).fold<int>(
      0,
      (n, c) =>
          n + rows(c['messages']).where((e) => e['pending'] == true).length,
    );
