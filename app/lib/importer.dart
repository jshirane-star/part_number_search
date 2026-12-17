import 'package:excel/excel.dart';

import 'models.dart';

final _dimKeys = {for (final d in dims) searchKey(d): d};

class ImportError implements Exception {
  final String message;
  ImportError(this.message);
  @override
  String toString() => message;
}

/// セルの値を文字にする。整数は「1005.0」ではなく「1005」に。
String cellText(Data? c) {
  final v = c?.value;
  if (v == null) return '';
  if (v is IntCellValue) return v.value.toString();
  if (v is DoubleCellValue) {
    final d = v.value;
    return d == d.roundToDouble() && d.abs() < 1e15 ? d.toInt().toString() : d.toString();
  }
  return v.toString().trim();
}

/// 品番表(xlsx)を読む。「品番」列があるシート → 金具、「形状コード」列があるシート → 形状。
Db importWorkbooks(List<(String name, List<int> bytes)> files) {
  var parts = <Part>[];
  var shapes = <Shape>[];
  for (final (_, bytes) in files) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (e) {
      throw ImportError('Excelファイルとして開けませんでした');
    }
    for (final sheet in book.tables.values) {
      final rows = sheet.rows;
      if (rows.length < 2) continue;
      final header = [for (final c in rows.first) searchKey(cellText(c))];
      List<Map<String, String>> records() => [
            for (final r in rows.skip(1))
              {
                for (var i = 0; i < header.length && i < r.length; i++)
                  if (header[i].isNotEmpty) header[i]: cellText(r[i])
              }
          ];
      String? get(Map<String, String> r, String jp) {
        final v = r[searchKey(jp)];
        return v == null || v.isEmpty ? null : v;
      }

      if (header.contains(searchKey('形状コード'))) {
        shapes = [
          for (final r in records())
            if (get(r, '形状コード') != null)
              Shape(
                code: get(r, '形状コード')!,
                type: get(r, 'タイプ'),
                dir: get(r, '方向'),
                angle: toNum(get(r, '角度')),
                std: get(r, 'ネジ規格'),
                om: get(r, 'おねじ/めねじ'),
                seat: get(r, 'シート'),
                feat: get(r, '特徴'),
              )
        ];
      } else if (header.contains(searchKey('品番'))) {
        var id = 0;
        parts = [
          for (final r in records())
            if (get(r, '品番') != null)
              Part(
                id: ++id,
                hinban: get(r, '品番')!,
                prefix: get(r, '接頭辞') ?? '',
                shape: get(r, '形状') ?? '',
                size: get(r, 'サイズ') ?? '',
                hose: toNum(get(r, 'ホース内径')),
                kuchi: get(r, '口金サイズ'),
                neji: get(r, 'ネジ'),
                feat: get(r, '特徴'),
                d: {
                  for (final e in r.entries)
                    if (_dimKeys.containsKey(e.key)) _dimKeys[e.key]!: toNum(e.value)
                },
                deleted: toNum(get(r, '削除フラグ')) == 1,
              )
        ];
      }
    }
  }
  if (parts.isEmpty) {
    throw ImportError('「品番」の列があるシートが見つかりませんでした');
  }
  final live = parts.where((p) => !p.deleted).length;
  final gone = parts.length - live;
  final names = files.map((f) => f.$1).join(', ');
  return Db(
    parts: parts,
    shapes: shapes,
    source: '$names ($live品番${gone > 0 ? '、廃番 $gone' : ''}・形状 ${shapes.length})',
  );
}
