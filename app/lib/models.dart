/// 金具データ(設計書の shapes / parts テーブルに合わせた形)と、品番検索の規則。
library;

/// 寸法の列(品番表の列名そのまま)。
const dims = ['HEX', 'HEX_Y', 'φY', 'A', 'B', 'C', 'HEX_D', 'φD', 'H', '球C', 'L'];

/// 全角英数字・全角記号・全角スペースを半角にし、英字を大文字にそろえる。
String nz(String? s) {
  if (s == null) return '';
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0xFF01 && r <= 0xFF5E) {
      b.writeCharCode(r - 0xFEE0);
    } else if (r == 0x3000) {
      b.write(' ');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().toUpperCase();
}

/// 検索キー: 空白を除き、全角→半角、小文字→大文字にそろえる(設計書「検索キー」)。
String searchKey(String? s) => nz(s).replaceAll(RegExp(r'\s+'), '');

double? toNum(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final t = nz(v.toString()).replaceAll(',', '').trim();
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

/// 寸法の欄の数: 全角、カンマの小数点(12,5)も読む。「12.」は 12 として扱う
double? parseDim(String s) {
  final t = nz(s).replaceAll(RegExp(r'[,、]'), '.').replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty || t == '.') return null;
  return double.tryParse(t.endsWith('.') ? t.substring(0, t.length - 1) : t);
}

/// 12.0 → "12"、9.5 → "9.5"
String fmt(num? v) {
  if (v == null) return '—';
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}

/// ネジ表記の大きさ: G1/2 → 0.5、1-1/16-12UN → 1.0625、M14×1.5 → 14。読めなければ最後
double threadSize(String s) {
  final t = nz(s).replaceFirst(RegExp(r'^[A-Z]+'), '');
  var m = RegExp(r'^(\d+)-(\d+)/(\d+)').firstMatch(t);
  if (m != null) return int.parse(m[1]!) + int.parse(m[2]!) / int.parse(m[3]!);
  m = RegExp(r'^(\d+)/(\d+)').firstMatch(t);
  if (m != null) return int.parse(m[1]!) / int.parse(m[2]!);
  m = RegExp(r'^(\d+(?:\.\d+)?)').firstMatch(t);
  return m != null ? double.parse(m[1]!) : 1e9;
}

/// 数字の部分を数として比べる並べ替え(9 < 12 < 9AAA にならず 9 < 9AAA < 12)。
int naturalCompare(String a, String b) {
  final re = RegExp(r'(\d+(?:\.\d+)?)|(\D+)');
  final ma = re.allMatches(a).toList(), mb = re.allMatches(b).toList();
  for (var i = 0; i < ma.length && i < mb.length; i++) {
    final x = ma[i], y = mb[i];
    int c;
    if (x.group(1) != null && y.group(1) != null) {
      c = double.parse(x.group(1)!).compareTo(double.parse(y.group(1)!));
    } else {
      c = x.group(0)!.compareTo(y.group(0)!);
    }
    if (c != 0) return c;
  }
  return ma.length.compareTo(mb.length);
}

class Shape {
  final String code;
  final String? type, dir, std, om, seat, feat;
  final double? angle;

  const Shape({
    required this.code,
    this.type,
    this.dir,
    this.angle,
    this.std,
    this.om,
    this.seat,
    this.feat,
  });

  static const empty = Shape(code: '');

  /// おねじ → オス、めねじ → ナット
  String? get sex => om == 'おねじ' ? 'オス' : (om == 'めねじ' ? 'ナット' : null);

  Map<String, Object?> toJson() => {
        'code': code,
        'type': type,
        'dir': dir,
        'angle': angle,
        'std': std,
        'om': om,
        'seat': seat,
        'feat': feat,
      };

  factory Shape.fromJson(Map<String, dynamic> j) => Shape(
        code: j['code'] as String,
        type: j['type'] as String?,
        dir: j['dir'] as String?,
        angle: toNum(j['angle']),
        std: j['std'] as String?,
        om: j['om'] as String?,
        seat: j['seat'] as String?,
        feat: j['feat'] as String?,
      );
}

class Part {
  final int id;
  final String hinban, prefix, shape, size;
  final double? hose;
  final String? kuchi, neji, feat;
  final Map<String, double?> d;
  final bool deleted;

  /// 品番の検索キー
  final String key;

  /// 形状の検索キー
  final String shapeKey;

  /// 形状テーブルの行(つないだ後に入る)
  Shape s = Shape.empty;

  Part({
    required this.id,
    required this.hinban,
    required this.prefix,
    required this.shape,
    required this.size,
    this.hose,
    this.kuchi,
    this.neji,
    this.feat,
    Map<String, double?>? d,
    this.deleted = false,
  })  : d = d ?? {},
        key = searchKey(hinban),
        shapeKey = searchKey(shape);

  Map<String, Object?> toJson() => {
        'id': id,
        'hinban': hinban,
        'prefix': prefix,
        'shape': shape,
        'size': size,
        'hose': hose,
        'kuchi': kuchi,
        'neji': neji,
        'feat': feat,
        'd': {for (final e in d.entries) if (e.value != null) e.key: e.value},
        'del': deleted ? 1 : 0,
      };

  factory Part.fromJson(Map<String, dynamic> j) => Part(
        id: j['id'] as int,
        hinban: j['hinban'] as String,
        prefix: j['prefix'] as String? ?? '',
        shape: j['shape'] as String? ?? '',
        size: j['size'] as String? ?? '',
        hose: toNum(j['hose']),
        kuchi: j['kuchi'] as String?,
        neji: j['neji'] as String?,
        feat: j['feat'] as String?,
        d: {
          for (final e in ((j['d'] as Map?) ?? {}).entries)
            e.key as String: toNum(e.value)
        },
        deleted: j['del'] == 1,
      );
}

/// 金具マスタ一式
class Db {
  final List<Part> parts;
  final List<Shape> shapes;
  final String source;
  final bool isSample;
  late final List<String> prefixes;

  Db({
    required this.parts,
    required this.shapes,
    required this.source,
    this.isSample = false,
  }) {
    final byCode = {for (final s in shapes) s.code: s};
    for (final p in parts) {
      p.s = byCode[p.shape] ?? Shape.empty;
    }
    prefixes = {
      for (final p in parts)
        if (searchKey(p.prefix).isNotEmpty) searchKey(p.prefix)
    }.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
  }

  Iterable<Part> get live => parts.where((p) => !p.deleted);

  Map<String, Object?> toJson() => {
        'source': source,
        'parts': parts.map((p) => p.toJson()).toList(),
        'shapes': shapes.map((s) => s.toJson()).toList(),
      };

  factory Db.fromJson(Map<String, dynamic> j) => Db(
        source: j['source'] as String? ?? '',
        parts: [
          for (final p in j['parts'] as List) Part.fromJson(p as Map<String, dynamic>)
        ],
        shapes: [
          for (final s in j['shapes'] as List) Shape.fromJson(s as Map<String, dynamic>)
        ],
      );
}

/// 「品番で探す」に入れた文字を、接頭辞・形状・サイズに読み分けたもの(仕様書4.12)。
class ParsedQuery {
  final String raw;
  final String? prefix, shape, size;
  const ParsedQuery({required this.raw, this.prefix, this.shape, this.size});

  /// 最初の語が接頭辞なら接頭辞、そうでなければ形状。次の語はサイズ。
  /// - で始まる語は異型サイズ。「GKC1005」のようにつながっていても読む。
  static ParsedQuery? parse(String q, List<String> prefixes) {
    final t = nz(q).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (t.isEmpty) return null;
    String? prefix, shape, size;
    var i = 0;
    for (final p in prefixes) {
      if (t[0].startsWith(p)) {
        prefix = p;
        if (t[0].length > p.length) {
          t[0] = t[0].substring(p.length);
        } else {
          i = 1;
        }
        break;
      }
    }
    final rest = t.sublist(i);
    final neg = rest.indexWhere((w) => w.startsWith('-'));
    if (neg >= 0) {
      size = rest.removeAt(neg);
    }
    if (rest.isNotEmpty) shape = rest[0];
    if (rest.length > 1 && size == null) size = rest[1];
    return ParsedQuery(raw: searchKey(q), prefix: prefix, shape: shape, size: size);
  }

  /// サイズが合うか。数字だけなら英字付きの派生(9 → 9AAA、9J)も合う。
  static bool sizeOk(String partSize, String t) {
    final s = searchKey(partSize);
    if (s == t) return true;
    if (RegExp(r'^\d+$').hasMatch(t)) {
      return RegExp('^${RegExp.escape(t)}[A-Z]').hasMatch(s);
    }
    return s.startsWith(t);
  }

  /// 0=形状が一致、1=頭が一致、2=途中に含む、3=品番の文字に含む、-1=当てはまらない
  int rank(Part p) {
    if (prefix != null && searchKey(p.prefix) != prefix) return -1;
    if (size != null && !sizeOk(p.size, size!)) return -1;
    if (shape != null) {
      if (p.shapeKey == shape) return 0;
      if (p.shapeKey.startsWith(shape!)) return 1;
      if (p.shapeKey.contains(shape!)) return 2;
      return p.key.contains(raw) ? 3 : -1;
    }
    return 0;
  }
}

/// 並べ替えの項目名
String sortName(String key) => const {
      'match': '一致順',
      'hinban': '品番',
      'hose': 'ホース内径',
      'L': '長さ L',
    }[key] ??
    key;

/// 並べ替えに使う値
Object? sortValue(Part p, String key) => switch (key) {
      'hinban' => p.hinban,
      'hose' => p.hose,
      _ => p.d[key],
    };

/// ボタンで選んだ値(複数可)。空なら「すべて」。同じ項目の中は「または」、項目どうしは「かつ」
typedef Selection = Map<String, Set<Object>>;

bool _has(Selection sel, String k, Object v) => sel[k]?.contains(v) ?? false;

/// ボタンで選ぶ絞り込み条件
class Facet {
  final String id, title;
  final String? unit;
  final Object? Function(Part) value;
  final List<String>? order;

  /// この条件を出すかどうか(ネジのときだけ、エルボのときだけ など)
  final bool Function(Selection sel)? visible;

  /// この条件を効かせる品番(「めねじ」はネジの品番だけ、角度はエルボだけ など)。
  /// [nejiStd] はネジの大きさ → それを持つネジ規格
  final bool Function(Part p, Selection sel, Map<Object, Set<String>> nejiStd)? applies;
  final String Function(Object v)? label;

  /// 並びの最後に回す値(「その他」など)
  final List<String> last;

  /// 大きさで並べるときの値(ネジの大きさなど)
  final double Function(Object v)? sizeOf;

  /// 選択肢に出す品番の範囲(ネジの大きさは、選んだネジ規格の品番だけ)
  final bool Function(Part p, Selection sel)? scope;

  const Facet({
    required this.id,
    required this.title,
    required this.value,
    this.unit,
    this.order,
    this.visible,
    this.label,
    this.last = const [],
    this.sizeOf,
    this.scope,
    this.applies,
  });

  bool isVisible(Selection sel) => visible?.call(sel) ?? true;

  String labelOf(Object v) =>
      label?.call(v) ?? (v is double ? fmt(v) : v.toString());

  int compare(Object a, Object b) {
    final la = last.contains(a), lb = last.contains(b);
    if (la != lb) return la ? 1 : -1;
    if (a is num && b is num) return a.compareTo(b);
    final sz = sizeOf;
    if (sz != null) {
      final c = sz(a).compareTo(sz(b));
      if (c != 0) return c;
    }
    final o = order;
    if (o != null) {
      int ix(Object v) {
        final i = o.indexOf(v.toString());
        return i < 0 ? 99 : i;
      }

      final c = ix(a).compareTo(ix(b));
      if (c != 0) return c;
    }
    return naturalCompare(a.toString(), b.toString());
  }
}

final facets = <Facet>[
  Facet(id: 'hose', title: 'ホース内径', unit: 'mm', value: (p) => p.hose),
  Facet(
    id: 'type',
    title: 'タイプ',
    value: (p) => p.s.type,
    order: const ['ネジ', 'フランジ', 'アイジョイント', 'パイプ'],
  ),
  Facet(
    id: 'om',
    title: 'おねじ / めねじ',
    value: (p) => p.s.om,
    order: const ['おねじ', 'めねじ'],
    visible: (sel) => _has(sel, 'type', 'ネジ'),
    applies: (p, sel, _) => p.s.type == 'ネジ',
    label: (v) => v == 'おねじ' ? 'おねじ (オス)' : (v == 'めねじ' ? 'めねじ (ナット)' : '$v'),
  ),
  Facet(
    id: 'std',
    title: 'ネジ規格',
    value: (p) => p.s.std,
    order: const ['ユニファイ', '管用平行(G)', 'メートル(M)', '管用テーパー(R)'],
    visible: (sel) => _has(sel, 'type', 'ネジ'),
    applies: (p, sel, _) => p.s.type == 'ネジ',
  ),
  // ネジの大きさ(G1/2 など)。ネジ規格を選んだときだけ出し、小さい順に並べる。
  // 規格ごとに効かせる: G1/2 だけ選んだら、G は G1/2 だけ、ほかに選んだ規格は全部出す
  Facet(
    id: 'neji',
    title: 'ネジ',
    value: (p) => (p.neji == null || p.neji!.isEmpty) ? null : p.neji,
    visible: (sel) => _has(sel, 'type', 'ネジ') && (sel['std']?.isNotEmpty ?? false),
    sizeOf: (v) => threadSize(v.toString()),
    scope: (p, sel) => p.s.std != null && _has(sel, 'std', p.s.std!),
    applies: (p, sel, nejiStd) =>
        p.s.type == 'ネジ' && sel['neji']!.any((v) => nejiStd[v]?.contains(p.s.std) ?? false),
  ),
  // シート面が空欄の形状は「その他」にまとめる
  Facet(
    id: 'seat',
    title: 'シート面',
    value: (p) => (p.s.seat == null || p.s.seat!.isEmpty) ? 'その他' : p.s.seat,
    last: const ['その他'],
  ),
  Facet(
    id: 'dir',
    title: '方向',
    value: (p) => p.s.dir,
    order: const ['ストレート', 'エルボ'],
  ),
  Facet(
    id: 'angle',
    title: '角度',
    value: (p) => p.s.angle,
    visible: (sel) => _has(sel, 'dir', 'エルボ'),
    applies: (p, sel, _) => p.s.dir == 'エルボ',
    label: (v) => '${fmt(v as num)}°',
  ),
  Facet(id: 'prefix', title: '接頭辞', value: (p) => p.prefix.isEmpty ? null : p.prefix),
];

/// 寸法の範囲(以上・以下)
class Range {
  final double? min, max;
  const Range([this.min, this.max]);
  bool get isSet => min != null || max != null;
}

/// 検索の結果
class SearchResult {
  final List<Part> hits;
  final ParsedQuery? query;

  /// 品番の入力だけで絞った件数(0なら「品番○○の金具はありません」)
  final int queryMatches;

  /// 条件ごとの、選べる値と、それを選んだときの件数
  final Map<String, List<MapEntry<Object, int>>> options;

  /// 寸法ごとの、値のある品番の最小・最大・件数
  final Map<String, (double, double, int)> dimStats;

  const SearchResult({
    required this.hits,
    required this.query,
    required this.queryMatches,
    required this.options,
    required this.dimStats,
  });
}

class SearchEngine {
  final Db db;
  late final Map<String, List<Object>> _allValues;
  late final Map<String, (double, double, int)> _dimStats;
  final Map<Object, Set<String>> _nejiStd = {};

  SearchEngine(this.db) {
    for (final p in db.live) {
      if (p.neji != null && p.neji!.isNotEmpty && p.s.std != null) {
        (_nejiStd[p.neji!] ??= {}).add(p.s.std!);
      }
    }
    _allValues = {};
    for (final f in facets) {
      final set = <Object>{};
      for (final p in db.live) {
        final v = f.value(p);
        if (v != null && v != '') set.add(v);
      }
      _allValues[f.id] = set.toList()..sort(f.compare);
    }
    _dimStats = {};
    for (final d in dims) {
      final vals = [for (final p in db.live) if (p.d[d] != null) p.d[d]!];
      if (vals.isEmpty) continue;
      vals.sort();
      _dimStats[d] = (vals.first, vals.last, vals.length);
    }
  }

  /// 見えなくなった項目の選択と、選んでいない規格のネジの大きさを外す
  void prune(Selection sel) {
    for (final f in facets) {
      if (!f.isVisible(sel)) sel.remove(f.id);
    }
    sel['neji']?.removeWhere((v) => !(_nejiStd[v]?.any((s) => _has(sel, 'std', s)) ?? false));
    sel.removeWhere((_, v) => v.isEmpty);
  }

  bool _passes(
    Part p,
    Selection sel,
    Map<String, Range> ranges, {
    String? skip,
  }) {
    for (final f in facets) {
      if (f.id == skip) continue;
      final want = sel[f.id];
      if (want == null || want.isEmpty || !f.isVisible(sel)) continue;
      if (f.applies != null && !f.applies!(p, sel, _nejiStd)) continue;
      if (!want.contains(f.value(p))) return false;
    }
    for (final e in ranges.entries) {
      final r = e.value;
      if (!r.isSet) continue;
      final v = p.d[e.key];
      if (v == null) return false;
      if (r.min != null && v < r.min!) return false;
      if (r.max != null && v > r.max!) return false;
    }
    return true;
  }

  /// 並べ替えに使える項目(一致順・品番・ホース内径と、値のある寸法)
  List<String> get sortKeys => ['match', 'hinban', 'hose', ...dims.where(_dimStats.containsKey)];

  /// [sortKey] で並べる。値が空欄の品番は、向きにかかわらず最後。同じ値どうしは一致順。
  SearchResult search(
    String q,
    Selection sel,
    Map<String, Range> ranges, {
    String sortKey = 'match',
    bool desc = false,
  }) {
    final pq = ParsedQuery.parse(q, db.prefixes);
    final base = <(Part, int)>[];
    for (final p in db.live) {
      final r = pq == null ? 0 : pq.rank(p);
      if (r >= 0) base.add((p, r));
    }
    int byMatch((Part, int) a, (Part, int) b) {
      var c = a.$2.compareTo(b.$2);
      if (c != 0) return c;
      c = naturalCompare(a.$1.prefix, b.$1.prefix);
      if (c != 0) return c;
      c = naturalCompare(a.$1.shapeKey, b.$1.shapeKey);
      if (c != 0) return c;
      return naturalCompare(a.$1.size, b.$1.size);
    }

    final hits = base.where((e) => _passes(e.$1, sel, ranges)).toList();
    if (sortKey == 'match') {
      hits.sort(byMatch);
    } else {
      hits.sort((a, b) {
        final x = sortValue(a.$1, sortKey), y = sortValue(b.$1, sortKey);
        if (x == null || y == null) {
          if (x == null && y == null) return byMatch(a, b);
          return x == null ? 1 : -1;
        }
        var c = x is num && y is num ? x.compareTo(y) : naturalCompare('$x', '$y');
        if (desc) c = -c;
        return c != 0 ? c : byMatch(a, b);
      });
    }

    final options = <String, List<MapEntry<Object, int>>>{};
    for (final f in facets) {
      if (!f.isVisible(sel)) continue;
      final cnt = <Object, int>{};
      for (final (p, _) in base) {
        if (!_passes(p, sel, ranges, skip: f.id)) continue;
        if (f.scope != null && !f.scope!(p, sel)) continue;
        final v = f.value(p);
        if (v == null || v == '') continue;
        cnt[v] = (cnt[v] ?? 0) + 1;
      }
      final all = f.scope == null
          ? _allValues[f.id]!
          : ({
              for (final p in db.live)
                if (f.scope!(p, sel) && f.value(p) != null) f.value(p)!
            }.toList()
            ..sort(f.compare));
      options[f.id] = [for (final v in all) MapEntry(v, cnt[v] ?? 0)];
    }
    return SearchResult(
      hits: [for (final e in hits) e.$1],
      query: pq,
      queryMatches: base.length,
      options: options,
      dimStats: _dimStats,
    );
  }
}
