import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanagu_search/importer.dart';
import 'package:kanagu_search/models.dart';
import 'package:kanagu_search/sample_data.dart';

void main() {
  final db = makeSample();
  final eng = SearchEngine(db);
  List<String> hits(String q, [Selection sel = const {}, Map<String, Range> r = const {}]) =>
      eng.search(q, sel, r).hits.map((p) => p.hinban).toList();

  test('検索キーのそろえ方', () {
    expect(searchKey('ｇｋｃｍ６０２８　６'), 'GKCM60286');
    expect(searchKey('gkcm6028 6'), 'GKCM60286');
  });

  test('品番の読み方(仕様書4.12の例)', () {
    expect(hits('').length, 81);
    expect(hits('1005').first, 'GKC1005 -0406');
    expect(hits('1005'), contains('GKC1005R 32'));
    expect(hits('1005').last, 'GKC1005R 32'); // 頭が一致は後ろ
    expect(hits('GKC 1005 9'), ['GKC1005 9', 'GKC1005 9AAA']);
    expect(hits('ｇｋｃ１００５　９'), ['GKC1005 9', 'GKC1005 9AAA']);
    expect(hits('GKC1005').length, 11);
    expect(hits('1004 -0204'), ['GKC1004 -0204']);
    expect(hits('0490'), ['GKC0490M 6', 'GKC0490M 9']);
    expect(hits('zzz'), isEmpty);
  });

  test('廃番は出さない', () {
    expect(hits('KKC 1001 38'), isEmpty);
  });

  test('ボタンと寸法で絞る', () {
    expect(hits('', {'type': {'ネジ'}}).length, 70);
    expect(hits('', {'type': {'ネジ'}, 'om': {'めねじ'}}).length, 49);
    expect(hits('', {'type': {'ネジ'}, 'om': {'めねじ'}, 'dir': {'エルボ'}}).length, 14);
    expect(hits('', {'type': {'ネジ'}, 'om': {'めねじ'}, 'dir': {'エルボ'}}, {'HEX': const Range(20)}).length, 9);
    // ネジ以外を選ぶと おねじ/めねじ の条件は使わない
    expect(hits('', {'type': {'フランジ'}, 'om': {'めねじ'}}).length, 6);
  });

  test('シート面で絞る', () {
    expect(hits('', {'seat': {'メス(30°)'}}).length, 29);
    expect(hits('', {'seat': {'Oリングシール'}}), containsAll(['GKC0490M 6', 'GKCFL61 19']));
    // シート面が空欄の形状(R101・EJ01・P90)は「その他」
    expect(hits('', {'seat': {'その他'}}).length, 8);
    final seats = eng.search('', {}, {}).options['seat']!.map((e) => e.key).toList();
    expect(seats.last, 'その他');
  });

  test('めねじはナットと表示する', () {
    expect(db.parts.firstWhere((p) => p.hinban == 'GKC1005 9').s.sex, 'ナット');
  });

  test('ネジの大きさで絞る', () {
    expect(threadSize('G1/2'), 0.5);
    expect(threadSize('1-1/16-12UN'), 1.0625);
    expect(threadSize('M14×1.5'), 14);
    // ネジ規格を選ぶまでは出さない
    expect(eng.search('', {'type': {'ネジ'}}, {}).options.containsKey('neji'), isFalse);
    final r = eng.search('', {'type': {'ネジ'}, 'std': {'管用平行(G)'}}, {});
    final sizes = r.options['neji']!.map((e) => e.key).toList();
    expect(sizes.first, 'G1/4');
    expect(sizes.every((v) => '$v'.startsWith('G')), isTrue); // 選んだ規格の大きさだけ
    // 大きさを選んでも、ほかの規格のボタンは押せる(件数が0にならない)
    final r2 = eng.search('', {'type': {'ネジ'}, 'std': {'管用平行(G)'}, 'neji': {'G1/2'}}, {});
    final stds = {for (final e in r2.options['std']!) e.key: e.value};
    expect(stds['ユニファイ'], greaterThan(0));
    expect(sizes.indexOf('G3/8') < sizes.indexOf('G1/2'), isTrue);
    expect(sizes.indexOf('G1/2') < sizes.indexOf('G1'), isTrue);
    expect(hits('', {'type': {'ネジ'}, 'std': {'管用平行(G)'}, 'neji': {'G1/2'}}),
        ['GJC1090 12', 'GKC1002 12', 'GKC1005 12', 'GKC1045 12', 'GKC1090 12', 'GNC1005 12', 'KKC1005 12']);
  });

  test('寸法の欄に小数点を入れられる', () {
    expect(parseDim('12.5'), 12.5);
    expect(parseDim('12.'), 12); // 打っている途中
    expect(parseDim('12,5'), 12.5); // カンマの小数点
    expect(parseDim('１２．５'), 12.5); // 全角
    expect(parseDim('.'), isNull);
    expect(parseDim(''), isNull);
    final h = hits('', {}, {'L': Range(parseDim('64.5'), parseDim('71,5'))});
    expect(h, isNotEmpty);
    for (final n in h) {
      final l = db.parts.firstWhere((p) => p.hinban == n).d['L']!;
      expect(l >= 64.5 && l <= 71.5, isTrue);
    }
  });

  test('複数選択: 同じ項目は「または」、項目どうしは「かつ」', () {
    expect(hits('', {'hose': {6.0}}).length, 12);
    expect(hits('', {'hose': {6.0, 9.0}}).length, 30);
    expect(hits('', {'hose': {6.0, 9.0}, 'type': {'ネジ'}}).length,
        hits('', {'hose': {6.0}, 'type': {'ネジ'}}).length + hits('', {'hose': {9.0}, 'type': {'ネジ'}}).length);
    // 「めねじ」はネジの品番にだけ効く。フランジ6品番は残る
    expect(hits('', {'type': {'ネジ', 'フランジ'}, 'om': {'めねじ'}}).length, 49 + 6);
    // 角度はエルボの品番にだけ効く
    expect(hits('', {'dir': {'エルボ', 'ストレート'}, 'angle': {45.0}}).length, 61 + 6);
    // ネジの大きさは規格ごと: G は G1/2 だけ、ユニファイは全部
    final h = hits('', {'type': {'ネジ'}, 'std': {'管用平行(G)', 'ユニファイ'}, 'neji': {'G1/2'}});
    final gs = h.map((n) => db.parts.firstWhere((p) => p.hinban == n)).where((p) => p.s.std == '管用平行(G)');
    expect(gs.every((p) => p.neji == 'G1/2'), isTrue);
    expect(h.length, 7 + hits('', {'type': {'ネジ'}, 'std': {'ユニファイ'}}).length);
  });

  test('見えなくなった選択は外れる', () {
    final Selection sel = {
      'type': {'ネジ'},
      'std': {'管用平行(G)', 'ユニファイ'},
      'neji': {'G1/2', '3/4-16UNF'},
      'om': {'めねじ'},
    };
    sel['std']!.remove('管用平行(G)');
    eng.prune(sel);
    expect(sel['neji'], {'3/4-16UNF'});
    sel['type']!.clear();
    eng.prune(sel);
    expect(sel.containsKey('om') || sel.containsKey('std') || sel.containsKey('neji'), isFalse);
  });

  test('並べ替え', () {
    List<String> sorted(String key, bool desc, [Selection sel = const {}]) =>
        eng.search('', sel, {}, sortKey: key, desc: desc).hits.map((p) => p.hinban).toList();
    expect(sorted('L', false).first, 'GKC1004 6J'); // L 52 がいちばん短い
    expect(sorted('L', true).first, 'KKCFL6190 32'); // L 149 がいちばん長い
    expect(sorted('hose', true).first, 'GKC1005 50');
    expect(sorted('hinban', false).first, 'AKCR101 6');
    // 値が空欄の品番(フランジ等の HEX)は、昇順でも降順でも最後
    final hexAsc = sorted('HEX', false), hexDesc = sorted('HEX', true);
    expect(db.parts.firstWhere((p) => p.hinban == hexAsc.last).d['HEX'], isNull);
    expect(db.parts.firstWhere((p) => p.hinban == hexDesc.last).d['HEX'], isNull);
    expect(hexDesc.first, 'GKC1005 50');
    expect(eng.sortKeys, containsAll(['match', 'hinban', 'hose', 'HEX', 'L', 'A']));
    expect(eng.sortKeys, isNot(contains('H'))); // 値がひとつもない寸法は出さない
  });

  test('ボタンごとの件数', () {
    final r = eng.search('', {'type': {'ネジ'}}, {});
    final types = {for (final e in r.options['type']!) e.key: e.value};
    expect(types['ネジ'], 70);
    expect(types['フランジ'], 6);
    expect(r.options.containsKey('om'), isTrue);
    expect(r.options.containsKey('angle'), isFalse);
  });

  test('保存して読み戻せる', () {
    final back = Db.fromJson(db.toJson());
    expect(SearchEngine(back).search('GKC 1005 9', {}, {}).hits.length, 2);
  });

  test('品番表(xlsx)の取り込み', () {
    final x = Excel.createExcel();
    final parts = x['parts'];
    parts.appendRow([for (final h in ['品番', '接頭辞', '形状', 'サイズ', 'ホース内径', 'HEX', 'φY', 'L', '削除フラグ']) TextCellValue(h)]);
    parts.appendRow([TextCellValue('GKC1005 9'), TextCellValue('GKC'), TextCellValue('1005'), TextCellValue('9'),
      const IntCellValue(9), const IntCellValue(19), null, const DoubleCellValue(60.5), const IntCellValue(0)]);
    parts.appendRow([TextCellValue('GKC0490M 6'), TextCellValue('GKC'), TextCellValue('0490M'), TextCellValue('6'),
      const IntCellValue(6), const IntCellValue(17), const IntCellValue(21), const IntCellValue(70), const IntCellValue(0)]);
    parts.appendRow([TextCellValue('KKC1005 12'), TextCellValue('KKC'), const IntCellValue(1005), TextCellValue('12'),
      const IntCellValue(12), const IntCellValue(24), null, null, const IntCellValue(1)]);
    final shapes = x['shapes'];
    shapes.appendRow([for (final h in ['形状コード', 'タイプ', '方向', '角度', 'ネジ規格', 'おねじ/めねじ']) TextCellValue(h)]);
    shapes.appendRow([TextCellValue('1005'), TextCellValue('ネジ'), TextCellValue('ストレート'), null,
      TextCellValue('管用平行(G)'), TextCellValue('めねじ')]);
    shapes.appendRow([TextCellValue('0490M'), TextCellValue('ネジ'), TextCellValue('エルボ'), const IntCellValue(90),
      TextCellValue('メートル(M)'), TextCellValue('おねじ')]);
    x.delete('Sheet1');
    final d = importWorkbooks([('test.xlsx', x.encode()!)]);
    expect(d.live.length, 2);
    expect(d.parts.length, 3);
    expect(d.parts[2].shape, '1005'); // 数で入っていても文字に
    expect(d.parts[0].d['L'], 60.5);
    expect(d.parts[1].d['φY'], 21);
    expect(d.parts[1].s.angle, 90);
    final e = SearchEngine(d);
    expect(e.search('', {'dir': {'エルボ'}}, {}).hits.single.hinban, 'GKC0490M 6');
    expect(e.search('490', {}, {}).hits.single.hinban, 'GKC0490M 6');
  });

  test('品番の列がないファイルはエラー', () {
    final x = Excel.createExcel();
    x['Sheet1'].appendRow([TextCellValue('なにか')]);
    x['Sheet1'].appendRow([TextCellValue('1')]);
    expect(() => importWorkbooks([('a.xlsx', x.encode()!)]), throwsA(isA<ImportError>()));
  });
}
