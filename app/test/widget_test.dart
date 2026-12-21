import 'package:flutter_test/flutter_test.dart';
import 'package:kanagu_search/main.dart';
import 'package:kanagu_search/sample_data.dart';
import 'package:kanagu_search/search_page.dart';
import 'package:material_ui/material_ui.dart';

String count(WidgetTester t) => (t.widget(find.byKey(const Key('count'))) as Text).data!;

void main() {
  testWidgets('品番の入力とボタンで候補が絞られる(スマホ幅)', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(KanaguApp(initialDb: makeSample()));
    expect(count(t), '81');

    // ホース内径を2つ選ぶ(シートで)
    await t.tap(find.text('条件で絞る'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-hose-6')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-hose-9')));
    await t.pumpAndSettle();
    expect(find.text('30件を表示'), findsOneWidget);
    await t.tap(find.byKey(const Key('chip-hose-すべて')));
    await t.pumpAndSettle();
    expect(find.text('81件を表示'), findsOneWidget);
    await t.tap(find.text('81件を表示'));
    await t.pumpAndSettle();

    await t.enterText(find.byKey(const Key('query')), 'GKC 1005 9');
    await t.pump();
    expect(count(t), '2');
    expect(find.text('GKC1005 9AAA'), findsOneWidget);

    await t.enterText(find.byKey(const Key('query')), 'zzz');
    await t.pump();
    expect(find.text('品番「zzz」の金具はありません。'), findsOneWidget);

    await t.enterText(find.byKey(const Key('query')), '');
    await t.pump();
    await t.tap(find.text('条件で絞る'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-type-ネジ')));
    await t.pumpAndSettle();
    expect(find.text('70件を表示'), findsOneWidget);
    // ネジを選ぶと おねじ/めねじ が出る
    await t.ensureVisible(find.byKey(const Key('chip-om-めねじ (ナット)')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-om-めねじ (ナット)')));
    await t.pumpAndSettle();
    expect(find.text('49件を表示'), findsOneWidget);
    expect(find.text('条件をすべて消す (2)'), findsOneWidget);
    await t.tap(find.text('49件を表示'));
    await t.pumpAndSettle();
    expect(count(t), '49');
    expect(find.text('条件で絞る (2つ選択中)'), findsOneWidget);
  });

  testWidgets('タブレット幅では条件が横に並び、詳細を開ける', (t) async {
    t.view.physicalSize = const Size(2560, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(KanaguApp(initialDb: makeSample()));
    await t.ensureVisible(find.byKey(const Key('chip-dir-エルボ')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip-dir-エルボ')));
    await t.pump();
    expect(count(t), '20');
    // 小数点を入れても消えない
    await t.enterText(find.byKey(const Key('dim-HEX-0')), '19.5');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('19.5'), findsOneWidget);
    expect(count(t), '9');
    await t.enterText(find.byKey(const Key('dim-HEX-0')), '20');
    await t.pump(const Duration(milliseconds: 300));
    expect(count(t), '9');
    // 並べ替え: HEX の降順
    await t.tap(find.byKey(const Key('sort-key')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(MenuItemButton, 'HEX').last);
    await t.pumpAndSettle();
    await t.tap(find.text('降順 ↓'));
    await t.pumpAndSettle();
    expect(find.byType(PartTile).evaluate().map((e) => (e.widget as PartTile).part.hinban).first, 'GKC1045 25'); // HEX 41 が同じなら品番順
    // 条件の枠のいちばん上の「条件をすべて消す」
    expect(find.text('条件をすべて消す (2)'), findsOneWidget);
    // 条件を下までスクロールしてホース内径が画面外に出ても、ボタンは枠の上に残る
    expect(t.getTopLeft(find.byKey(const Key('chip-hose-すべて'))).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('reset'))).dy));
    expect(t.getTopLeft(find.byKey(const Key('reset'))).dy, lessThan(300));
    await t.tap(find.text('GJC1090 12'));
    await t.pumpAndSettle();
    expect(find.text('メス(30°)'), findsOneWidget);
    expect(find.text('最近見た品番:'), findsNothing); // 詳細画面の上
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('最近見た品番:'), findsOneWidget);
    await t.tap(find.byKey(const Key('reset')));
    await t.pump();
    expect(count(t), '81');
    expect(find.text('条件をすべて消す'), findsOneWidget);
  });
}
