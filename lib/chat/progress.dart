// How far the assistant has got with a bigger question: its plan, and
// each thing it did on the way (searches, counts, files it made).
// Plain values, kept with the reply so the steps can be read later.

class PlanStep {
  const PlanStep(this.title, this.status);

  final String title;

  /// 'pending', 'active', 'done' or 'skipped'.
  final String status;

  static const _known = ['pending', 'active', 'done', 'skipped'];

  factory PlanStep.fromJson(Map json) => PlanStep(
    '${json['title'] ?? ''}',
    _known.contains(json['status']) ? json['status'] : 'pending',
  );

  Map<String, dynamic> toJson() => {'title': title, 'status': status};
}

class Activity {
  const Activity({
    required this.id,
    required this.kind,
    required this.status,
    this.table,
    this.name,
    this.count,
    this.pages,
    this.fileId,
  });

  final String id;

  /// query, count, explore, file, pdf, pptx, aggregate, xlsx, action or
  /// design.
  final String kind;

  /// 'running', 'done' or 'failed'.
  final String status;

  /// The id of the table it worked on.
  final String? table;
  final String? name;
  final int? count;
  final int? pages;
  final String? fileId;

  bool get running => status == 'running';

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  static String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

  factory Activity.fromJson(Map json) => Activity(
    id: '${json['id']}',
    kind: '${json['kind'] ?? ''}',
    status: const ['done', 'failed'].contains(json['status'])
        ? json['status']
        : 'running',
    table: _str(json['table']),
    name: _str(json['name']),
    count: _int(json['count']),
    pages: _int(json['pages']),
    fileId: _str(json['fileId']),
  );

  /// This activity told about again: the newer word wins, and what it
  /// leaves out is kept.
  Activity merge(Activity later) => Activity(
    id: id,
    kind: later.kind.isEmpty ? kind : later.kind,
    status: later.status,
    table: later.table ?? table,
    name: later.name ?? name,
    count: later.count ?? count,
    pages: later.pages ?? pages,
    fileId: later.fileId ?? fileId,
  );

  Activity marked(String status) => Activity(
    id: id,
    kind: kind,
    status: status,
    table: table,
    name: name,
    count: count,
    pages: pages,
    fileId: fileId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'status': status,
    'table': ?table,
    'name': ?name,
    'count': ?count,
    'pages': ?pages,
    'fileId': ?fileId,
  };
}

class ChatProgress {
  const ChatProgress({
    this.plan = const [],
    this.activities = const [],
    this.charts = const [],
    this.actions = const [],
    this.designs = const [],
  });

  final List<PlanStep> plan;
  final List<Activity> activities;

  /// Cards the desktop draws. The phone keeps them as sent and says
  /// only that they are there.
  final List<Map<String, dynamic>> charts;
  final List<Map<String, dynamic>> actions;
  final List<Map<String, dynamic>> designs;

  bool get blank =>
      plan.isEmpty &&
      activities.isEmpty &&
      charts.isEmpty &&
      actions.isEmpty &&
      designs.isEmpty;

  /// Whether there are steps worth opening.
  bool get hasSteps => plan.isNotEmpty || activities.isNotEmpty;

  int get done => plan.where((p) => p.status == 'done').length;

  ChatProgress _with({
    List<PlanStep>? plan,
    List<Activity>? activities,
    List<Map<String, dynamic>>? charts,
    List<Map<String, dynamic>>? actions,
    List<Map<String, dynamic>>? designs,
  }) => ChatProgress(
    plan: plan ?? this.plan,
    activities: activities ?? this.activities,
    charts: charts ?? this.charts,
    actions: actions ?? this.actions,
    designs: designs ?? this.designs,
  );

  /// The plan arrives whole each time and takes the last one's place.
  ChatProgress withPlan(Object? steps) => _with(
    plan: [
      if (steps is List)
        for (final s in steps)
          if (s is Map) PlanStep.fromJson(s),
    ],
  );

  ChatProgress withActivity(Object? json) {
    if (json is! Map) return this;
    final next = Activity.fromJson(json);
    final at = activities.indexWhere((a) => a.id == next.id);
    return _with(
      activities: at < 0
          ? [...activities, next]
          : [
              for (var i = 0; i < activities.length; i++)
                i == at ? activities[i].merge(next) : activities[i],
            ],
    );
  }

  static List<Map<String, dynamic>> _put(
    List<Map<String, dynamic>> list,
    Object? card,
  ) {
    if (card is! Map) return list;
    final next = Map<String, dynamic>.from(card);
    final at = list.indexWhere((c) => '${c['id']}' == '${next['id']}');
    return at < 0
        ? [...list, next]
        : [for (var i = 0; i < list.length; i++) i == at ? next : list[i]];
  }

  ChatProgress withChart(Object? card) => _with(charts: _put(charts, card));

  ChatProgress withAction(Object? card) => _with(actions: _put(actions, card));

  ChatProgress withDesign(Object? card) => _with(designs: _put(designs, card));

  /// The reply is over: nothing is still running.
  ChatProgress settled() => _with(
    activities: [for (final a in activities) a.running ? a.marked('done') : a],
  );

  /// The step being worked on: the one marked active, else the first
  /// still waiting. None once the reply is over.
  PlanStep? current(bool working) {
    if (!working) return null;
    for (final p in plan) {
      if (p.status == 'active') return p;
    }
    for (final p in plan) {
      if (p.status == 'pending') return p;
    }
    return null;
  }

  /// The last activity still running.
  Activity? get running {
    for (final a in activities.reversed) {
      if (a.running) return a;
    }
    return null;
  }

  static List<Map<String, dynamic>> _maps(Object? json) => [
    if (json is List)
      for (final c in json)
        if (c is Map) Map<String, dynamic>.from(c),
  ];

  factory ChatProgress.fromJson(Object? json) {
    if (json is! Map) return const ChatProgress();
    return ChatProgress(
      plan: [for (final p in _maps(json['plan'])) PlanStep.fromJson(p)],
      activities: [
        for (final a in _maps(json['activities']))
          if (a['id'] != null) Activity.fromJson(a),
      ],
      charts: _maps(json['charts']),
      actions: _maps(json['actions']),
      designs: _maps(json['designs']),
    );
  }

  Map<String, dynamic> toJson() => {
    'plan': [for (final p in plan) p.toJson()],
    'activities': [for (final a in activities) a.toJson()],
    if (charts.isNotEmpty) 'charts': charts,
    if (actions.isNotEmpty) 'actions': actions,
    if (designs.isNotEmpty) 'designs': designs,
  };
}
