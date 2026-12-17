import 'models.dart';

/// 品番表を読み込むまでの仮のデータ。実在の品番ではない。
Db makeSample() {
  const shapeRows = [
    ['1001', 'ネジ', 'ストレート', null, 'ユニファイ', 'おねじ', 'オス(37°フレア)', 'ユニファイおねじ 37°フレア'],
    ['1002', 'ネジ', 'ストレート', null, '管用平行(G)', 'おねじ', 'オス(30°)', '管用平行おねじ オスシート'],
    ['1004', 'ネジ', 'ストレート', null, 'ユニファイ', 'めねじ', 'メス(37°フレア)', 'ユニファイめねじ 37°フレア'],
    ['1005', 'ネジ', 'ストレート', null, '管用平行(G)', 'めねじ', 'メス(30°)', '管用平行めねじ メスシート'],
    ['1005R', 'ネジ', 'ストレート', null, '管用平行(G)', 'めねじ', 'メス(30°)', '管用平行めねじ φ32用'],
    ['1045', 'ネジ', 'エルボ', 45, '管用平行(G)', 'めねじ', 'メス(30°)', '管用平行めねじ 45°エルボ'],
    ['1090', 'ネジ', 'エルボ', 90, '管用平行(G)', 'めねじ', 'メス(30°)', '管用平行めねじ 90°エルボ'],
    ['M6028', 'ネジ', 'ストレート', null, 'メートル(M)', 'めねじ', 'メス(24°)', 'メートルめねじ 24°コーン'],
    ['MEL45', 'ネジ', 'エルボ', 45, 'メートル(M)', 'めねじ', 'メス(24°)', 'メートルめねじ 45°エルボ'],
    ['0490M', 'ネジ', 'エルボ', 90, 'メートル(M)', 'おねじ', 'Oリングシール', 'メートルおねじ 90°エルボ'],
    ['R101', 'ネジ', 'ストレート', null, '管用テーパー(R)', 'おねじ', null, '管用テーパーおねじ'],
    ['FL61', 'フランジ', 'ストレート', null, null, null, 'Oリングシール', 'フランジ 3000psi'],
    ['FL6190', 'フランジ', 'エルボ', 90, null, null, 'Oリングシール', 'フランジ 3000psi 90°エルボ'],
    ['EJ01', 'アイジョイント', 'ストレート', null, null, null, null, 'アイジョイント'],
    ['P90', 'パイプ', 'エルボ', 90, null, null, null, 'パイプ 90°曲げ'],
  ];
  final shapes = [
    for (final r in shapeRows)
      Shape(
        code: r[0] as String,
        type: r[1] as String?,
        dir: r[2] as String?,
        angle: toNum(r[3]),
        std: r[4] as String?,
        om: r[5] as String?,
        seat: r[6] as String?,
        feat: r[7] as String?,
      )
  ];
  final byCode = {for (final s in shapes) s.code: s};

  const hex = {6: 17, 9: 19, 12: 22, 15: 27, 19: 32, 25: 41, 32: 50, 38: 60, 50: 75};
  const kuchi = {6: '-04', 9: '-06', 12: '-08', 15: '-10', 19: '-12', 25: '-16', 32: '-20', 38: '-24', 50: '-32'};
  const thread = {
    'ユニファイ': {6: '9/16-18UNF', 9: '3/4-16UNF', 12: '7/8-14UNF', 15: '1-1/16-12UN', 19: '1-3/16-12UN', 25: '1-7/16-12UN', 32: '1-11/16-12UN', 38: '2-12UN', 50: '2-1/2-12UN'},
    '管用平行(G)': {6: 'G1/4', 9: 'G3/8', 12: 'G1/2', 15: 'G5/8', 19: 'G3/4', 25: 'G1', 32: 'G1-1/4', 38: 'G1-1/2', 50: 'G2'},
    'メートル(M)': {6: 'M14×1.5', 9: 'M18×1.5', 12: 'M22×1.5', 15: 'M26×1.5', 19: 'M30×2', 25: 'M36×2', 32: 'M45×2', 38: 'M52×2', 50: 'M64×2'},
    '管用テーパー(R)': {6: 'R1/4', 9: 'R3/8', 12: 'R1/2', 15: 'R5/8', 19: 'R3/4', 25: 'R1', 32: 'R1-1/4', 38: 'R1-1/2', 50: 'R2'},
  };
  const plan = [
    ('GKC', '1001', [6, 9, 12, 15, 19, 25]), ('KKC', '1001', [9, 12, 19, 32]),
    ('GKC', '1002', [6, 9, 12, 15, 19]), ('GKC', '1004', [6, 9, 12, 15, 19, 25, 32]),
    ('GFC', '1004', [6, 9, 12]), ('GKC', '1005', [6, 9, 12, 15, 19, 25, 38, 50]),
    ('KKC', '1005', [9, 12, 19, 25]), ('GNC', '1005', [12, 19]), ('GKC', '1005R', [32]),
    ('GKC', '1045', [9, 12, 19, 25]), ('GKC', '1090', [6, 9, 12, 15, 19, 25]),
    ('GJC', '1090', [9, 12]), ('GKC', 'M6028', [6, 9, 12, 15]), ('GFC', 'M6028', [6, 9]),
    ('GKC', 'MEL45', [9, 12]), ('GKC', '0490M', [6, 9]), ('AKC', 'R101', [6, 9, 12]),
    ('GKC', 'FL61', [19, 25, 32, 38]), ('KKC', 'FL6190', [25, 32]),
    ('GKC', 'EJ01', [9, 12, 19]), ('NFC', 'P90', [12, 19]),
  ];

  final parts = <Part>[];
  var id = 1;
  void add(String pre, String code, String size, int n,
      {String? feat, String? kuchiOver, String? nejiOver, Map<String, double>? dOver, bool deleted = false}) {
    final sh = byCode[code]!;
    final elbow = sh.dir == 'エルボ', fl = sh.type == 'フランジ', neji = sh.type == 'ネジ';
    double r1(num x) => (x * 10).round() / 10;
    final d = <String, double?>{
      'HEX': neji ? (hex[n]! + (pre == 'KKC' ? 3 : 0)).toDouble() : null,
      'φY': fl ? (n + 4).toDouble() : null,
      'A': elbow ? (n * 1.4 + 28).roundToDouble() : null,
      'B': elbow ? (n * 1.1 + 22).roundToDouble() : null,
      'C': fl ? (n * 0.9 + 14).roundToDouble() : null,
      'φD': fl ? r1(n * 1.3 + 5) : null,
      'L': (48 + n * 1.9 + (elbow ? 24 : 0) + (pre == 'KKC' ? 6 : 0) + (fl ? 10 : 0)).roundToDouble(),
      ...?dOver,
    };
    parts.add(Part(
      id: id++,
      hinban: '$pre$code $size',
      prefix: pre,
      shape: code,
      size: size,
      hose: n.toDouble(),
      kuchi: kuchiOver ?? (neji ? kuchi[n] : null),
      neji: nejiOver ?? (sh.std != null ? thread[sh.std]![n] : null),
      feat: feat,
      d: d,
      deleted: deleted,
    ));
  }

  for (final (pre, code, sizes) in plan) {
    for (final s in sizes) {
      add(pre, code, '$s', s, feat: pre == 'GKC' && code == '1090' && s == 25 ? 'ヘッドHEX36付' : null);
    }
  }
  add('GKC', '1005', '9AAA', 9, feat: 'ナット幅が標準より広い (HEX22)', dOver: {'HEX': 22});
  add('GKC', '1004', '6J', 6, feat: '短尺タイプ', dOver: {'L': 52});
  add('GKC', '1004', '-0204', 6, feat: '口金 -02、ホース 6', kuchiOver: '-02', nejiOver: '7/16-20UNF', dOver: {'HEX': 14});
  add('GKC', '1005', '-0406', 9, feat: '口金 -04、ホース 9', kuchiOver: '-04', nejiOver: 'G1/4', dOver: {'HEX': 19});
  add('GKC', '1001', '12J', 12, feat: 'シート面間距離:5.5mm');
  add('KKC', '1001', '38', 38, deleted: true);

  final live = parts.where((p) => !p.deleted).length;
  return Db(
    parts: parts,
    shapes: shapes,
    source: 'サンプルデータ ($live品番)。本番の品番表は右上のボタンから読み込む',
    isSample: true,
  );
}
