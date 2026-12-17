import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// 金具の詳細(仕様書4.12「詳細に出す項目」)
class DetailPage extends StatelessWidget {
  final Part part;
  const DetailPage({super.key, required this.part});

  @override
  Widget build(BuildContext context) {
    final p = part, s = part.s;
    final mute = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget section(String title, List<(String, String?)> rows) {
      final items = rows.where((r) => r.$2 != null && r.$2!.isNotEmpty).toList();
      if (items.isEmpty) return const SizedBox.shrink();
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: mute, fontSize: 14)),
            const SizedBox(height: 4),
            LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth >= 560 ? 2 : 1;
              final w = (box.maxWidth - (cols - 1) * 24) / cols;
              return Wrap(spacing: 24, children: [
                for (final (k, v) in items)
                  SizedBox(
                    width: w,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
                      ),
                      child: Row(children: [
                        Text(k, style: TextStyle(color: mute, fontSize: 16)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(v!,
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                        ),
                      ]),
                    ),
                  ),
              ]);
            }),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(p.hinban, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(children: [
                section('品番', [
                  ('接頭辞', p.prefix),
                  ('形状', p.shape),
                  ('サイズ', p.size),
                  ('ホース内径', p.hose == null ? null : '${fmt(p.hose)} mm'),
                  ('口金サイズ', p.kuchi),
                  ('ネジ', p.neji),
                  ('長さ L', p.d['L'] == null ? '長さ未登録' : '${fmt(p.d['L'])} mm'),
                ]),
                section('形状 ${p.shape}', [
                  ('タイプ', s.type),
                  ('おねじ/めねじ', s.om == null ? null : '${s.om} (${s.sex})'),
                  ('ネジ規格', s.std),
                  ('方向', s.dir),
                  ('角度', s.angle == null ? null : '${fmt(s.angle)}°'),
                  ('シート面', s.seat),
                  ('形状の特徴', s.feat),
                ]),
                section('寸法 (mm)', [
                  for (final d in dims)
                    if (d != 'L') (d, p.d[d] == null ? null : fmt(p.d[d])),
                ]),
                section('特徴', [('', p.feat)]),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('在庫・棚番号・売価は、在庫テーブル・売価テーブルとつないだときに表示します。',
                      style: TextStyle(color: mute, fontSize: 13)),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
