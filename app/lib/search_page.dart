import 'dart:async';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'detail_page.dart';
import 'filter_panel.dart';
import 'importer.dart';
import 'main.dart' show accent;
import 'models.dart';
import 'sample_data.dart';
import 'storage.dart';

/// 一覧に一度に出す件数(仕様書4.12)
const maxShown = 50;

class SearchPage extends StatefulWidget {
  final Storage? storage;
  final Db initialDb;
  final bool loadSaved;

  const SearchPage({super.key, this.storage, required this.initialDb, this.loadSaved = true});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late Db db = widget.initialDb;
  late SearchEngine engine = SearchEngine(db);
  final queryCtl = TextEditingController();
  final Selection sel = {};
  final ranges = <String, Range>{};
  final dimCtl = <String, TextEditingController>{};
  List<String> recent = [];
  Timer? _dimTimer;
  bool busy = false;
  String sortKey = 'match';
  bool desc = false;

  @override
  void initState() {
    super.initState();
    for (final d in dims) {
      dimCtl['$d.0'] = TextEditingController();
      dimCtl['$d.1'] = TextEditingController();
    }
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final st = widget.storage;
    if (st == null) return;
    final r = await st.loadRecent();
    final so = await st.loadSort();
    final saved = widget.loadSaved ? await st.loadDb() : null;
    if (!mounted) return;
    setState(() {
      recent = r;
      if (so != null) {
        sortKey = so.$1;
        desc = so.$2;
      }
      if (saved != null) _setDb(saved);
    });
  }

  @override
  void dispose() {
    queryCtl.dispose();
    for (final c in dimCtl.values) {
      c.dispose();
    }
    _dimTimer?.cancel();
    super.dispose();
  }

  void _setDb(Db d) {
    db = d;
    engine = SearchEngine(d);
    _clearAll();
  }

  void _clearAll() {
    sel.clear();
    ranges.clear();
    for (final c in dimCtl.values) {
      c.clear();
    }
  }

  SearchResult _search() {
    if (!engine.sortKeys.contains(sortKey)) sortKey = 'match';
    return engine.search(queryCtl.text, sel, ranges, sortKey: sortKey, desc: desc);
  }

  void _setSort(String key, bool d) {
    setState(() {
      sortKey = key;
      desc = d;
    });
    widget.storage?.saveSort(key, d);
  }

  /// 値を押すと選ぶ/外す(複数可)。null は「すべて」
  void _select(String facet, Object? value) {
    final set = sel.putIfAbsent(facet, () => <Object>{});
    if (value == null) {
      set.clear();
    } else if (!set.remove(value)) {
      set.add(value);
    }
    engine.prune(sel);
  }

  void _dimChanged(String dim) {
    ranges[dim] = Range(parseDim(dimCtl['$dim.0']!.text), parseDim(dimCtl['$dim.1']!.text));
  }

  int get _activeCount =>
      sel.values.where((v) => v.isNotEmpty).length + ranges.values.where((r) => r.isSet).length;

  Future<void> _openDetail(Part p) async {
    final r = [p.hinban, ...recent.where((h) => h != p.hinban)].take(5).toList();
    setState(() => recent = r);
    widget.storage?.saveRecent(r);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DetailPage(part: p)));
  }

  void _toast(String t) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t, style: const TextStyle(fontSize: 16))));
  }

  Future<void> _import() async {
    final List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['xlsx']);
    } catch (e) {
      _toast('ファイルを選べませんでした: $e');
      return;
    }
    if (picked.isEmpty) return;
    setState(() => busy = true);
    try {
      final files = <(String, List<int>)>[
        for (final f in picked) (f.name, await f.readAsBytes())
      ];
      final newDb = await Isolate.run(() => importWorkbooks(files));
      var saved = true;
      try {
        await widget.storage?.saveDb(newDb);
      } catch (_) {
        saved = false;
      }
      if (!mounted) return;
      setState(() => _setDb(newDb));
      final live = newDb.live.length;
      _toast('$live品番を読み込みました'
          '${saved ? '' : '(この端末に保存できなかったため、閉じると消えます)'}'
          '${newDb.shapes.isEmpty ? '。「形状コード」のシートが無いため、タイプなどでは絞れません' : ''}');
    } catch (e) {
      _toast('読み込めませんでした: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _resetSample() async {
    await widget.storage?.clearDb();
    if (!mounted) return;
    setState(() => _setDb(makeSample()));
    _toast('サンプルデータに戻しました');
  }

  Widget _filterPanel(SearchResult res, VoidCallback rebuild) => FilterPanel(
        result: res,
        selected: sel,
        dimControllers: dimCtl,
        onSelect: (f, v) {
          _select(f, v);
          rebuild();
        },
        onDimChanged: (d) {
          _dimChanged(d);
          _dimTimer?.cancel();
          _dimTimer = Timer(const Duration(milliseconds: 250), rebuild);
        },
      );

  Widget _resetBar(VoidCallback rebuild) => ResetBar(
        activeCount: _activeCount,
        onReset: () {
          _clearAll();
          rebuild();
        },
      );

  Future<void> _openFilterSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final res = _search();
        void rebuild() {
          setState(() {});
          setSheet(() {});
        }

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (ctx, scroll) => Column(children: [
            _resetBar(rebuild),
            Divider(height: 1, color: Theme.of(ctx).dividerColor),
            Expanded(
              child: SingleChildScrollView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _filterPanel(res, rebuild),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text('${res.hits.length}件を表示',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _search();
    return Scaffold(
      appBar: AppBar(
        title: const Text('金具の品番検索'),
        actions: [
          IconButton(
            tooltip: '品番表を読み込む (.xlsx)',
            icon: const Icon(Icons.upload_file),
            onPressed: busy ? null : _import,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'import') _import();
              if (v == 'sample') _resetSample();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'import', child: Text('品番表を読み込む (.xlsx)')),
              if (!db.isSample) const PopupMenuItem(value: 'sample', child: Text('サンプルに戻す')),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 840;
        final list = _ResultList(
          result: res,
          queryText: queryCtl.text.trim(),
          activeCount: _activeCount,
          onTap: _openDetail,
          bottomPadding: wide ? 16 : 96,
          sortKeys: engine.sortKeys,
          sortKey: sortKey,
          desc: desc,
          onSort: _setSort,
        );
        return Column(children: [
          _SearchHeader(
            controller: queryCtl,
            source: db.source,
            recent: recent,
            busy: busy,
            onChanged: () => setState(() {}),
            onRecent: (h) => setState(() => queryCtl.text = h),
          ),
          Expanded(
            child: wide
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 380,
                          child: Card(
                            margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                            child: Column(children: [
                              _resetBar(() => setState(() {})),
                              Divider(height: 1, color: Theme.of(context).dividerColor),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                  child: _filterPanel(res, () => setState(() {})),
                                ),
                              ),
                            ]),
                          ),
                        ),
                        Expanded(child: list),
                      ]),
                    ),
                  )
                : list,
          ),
        ]);
      }),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: LayoutBuilder(builder: (context, _) {
        if (MediaQuery.sizeOf(context).width >= 840) return const SizedBox.shrink();
        final n = _activeCount;
        return SizedBox(
          height: 60,
          child: FloatingActionButton.extended(
            onPressed: _openFilterSheet,
            backgroundColor: accent,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.tune),
            label: Text(n > 0 ? '条件で絞る ($nつ選択中)' : '条件で絞る',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        );
      }),
    );
  }
}

class _SearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final String source;
  final List<String> recent;
  final bool busy;
  final VoidCallback onChanged;
  final ValueChanged<String> onRecent;

  const _SearchHeader({
    required this.controller,
    required this.source,
    required this.recent,
    required this.busy,
    required this.onChanged,
    required this.onRecent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF111111),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('データ: $source', style: const TextStyle(color: Color(0xFFAEB3BA), fontSize: 13)),
        if (busy) const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator()),
        const SizedBox(height: 8),
        TextField(
          key: const Key('query'),
          controller: controller,
          onChanged: (_) => onChanged(),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 22, color: Color(0xFF111111)),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: '品番で探す 例: GKC 1005 9 / 1005',
            hintStyle: const TextStyle(color: Color(0xFF8A8F96), fontSize: 18),
            prefixIcon: const Icon(Icons.search, color: Color(0xFF5B6068)),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: '入力を消す',
                    icon: const Icon(Icons.close, color: Color(0xFF5B6068)),
                    onPressed: () {
                      controller.clear();
                      onChanged();
                    },
                  ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: accent, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        if (recent.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('最近見た品番:', style: TextStyle(color: Color(0xFFAEB3BA), fontSize: 14)),
              for (final h in recent)
                ActionChip(
                  label: Text(h),
                  onPressed: () => onRecent(h),
                  backgroundColor: const Color(0xFF222222),
                  labelStyle: const TextStyle(color: Color(0xFFDDDDDD)),
                  side: const BorderSide(color: Color(0xFF444444)),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _ResultList extends StatelessWidget {
  final SearchResult result;
  final String queryText;
  final int activeCount;
  final ValueChanged<Part> onTap;
  final double bottomPadding;
  final List<String> sortKeys;
  final String sortKey;
  final bool desc;
  final void Function(String key, bool desc) onSort;

  const _ResultList({
    required this.result,
    required this.queryText,
    required this.activeCount,
    required this.onTap,
    required this.bottomPadding,
    required this.sortKeys,
    required this.sortKey,
    required this.desc,
    required this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    final hits = result.hits;
    final shown = hits.take(maxShown).toList();
    final mute = Theme.of(context).colorScheme.onSurfaceVariant;
    final sub = [
      '件 該当',
      if (result.query != null) '品番「$queryText」',
      if (activeCount > 0) '条件 $activeCountつ',
    ].join(' ・ ');

    final header = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
        Text('${hits.length}',
            key: const Key('count'),
            style: const TextStyle(fontSize: 52, height: 1, fontWeight: FontWeight.w700, color: accent)),
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(sub, style: TextStyle(color: mute))),
        _SortBar(keys: sortKeys, sortKey: sortKey, desc: desc, onSort: onSort),
      ]),
    );

    Widget message(String t) => Card(
          child: Padding(padding: const EdgeInsets.all(18), child: Text(t, style: const TextStyle(fontSize: 18))),
        );

    final extra = hits.isEmpty
        ? message(result.query != null && result.queryMatches == 0
            ? '品番「$queryText」の金具はありません。'
            : '条件に合う金具がありません。条件を減らしてください。')
        : hits.length > maxShown
            ? Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('ほかに ${hits.length - maxShown} 件あります。条件を足してください。',
                    style: TextStyle(color: mute, fontSize: 16)),
              )
            : null;

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
      itemCount: shown.length + 1 + (extra == null ? 0 : 1),
      itemBuilder: (context, i) {
        if (i == 0) return header;
        if (i <= shown.length) return PartTile(part: shown[i - 1], sortKey: sortKey, onTap: () => onTap(shown[i - 1]));
        return extra!;
      },
    );
  }
}

class PartTile extends StatelessWidget {
  final Part part;
  final VoidCallback onTap;

  /// 並べ替えに使っている項目。その数字に色を付け、一覧にない寸法なら足す
  final String sortKey;
  const PartTile({super.key, required this.part, required this.onTap, this.sortKey = 'match'});

  @override
  Widget build(BuildContext context) {
    final s = part.s;
    final mute = Theme.of(context).colorScheme.onSurfaceVariant;
    final meta = [
      s.type,
      if (s.om != null) '${s.om} (${s.sex})',
      s.std,
      if (s.dir != null) s.dir! + (s.angle != null ? ' ${fmt(s.angle)}°' : ''),
    ].whereType<String>().join(' ・ ');

    Widget fig(String key, String label, double? v, bool left) => Padding(
          padding: EdgeInsets.only(left: left ? 0 : 14, right: left ? 18 : 0),
          child: Column(crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
            Text(label, style: TextStyle(fontSize: 13, color: mute)),
            Text(fmt(v),
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: key == sortKey ? accent : null)),
          ]),
        );
    final extraDim = dims.contains(sortKey) && sortKey != 'HEX' && sortKey != 'L';
    Widget figs(bool left) => Row(mainAxisSize: MainAxisSize.min, children: [
          fig('hose', 'ホース内径', part.hose, left),
          fig('HEX', 'HEX', part.d['HEX'], left),
          if (extraDim) fig(sortKey, sortKey, part.d[sortKey], left),
          fig('L', '長さ L', part.d['L'], left),
        ]);
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(part.hinban, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      Text(meta.isEmpty ? '形状 ${part.shape}' : meta, style: TextStyle(color: mute, fontSize: 15)),
    ]);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: LayoutBuilder(builder: (context, box) {
            if (box.maxWidth < 440) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                title,
                const SizedBox(height: 6),
                figs(true),
              ]);
            }
            return Row(children: [Expanded(child: title), figs(false)]);
          }),
        ),
      ),
    );
  }
}

/// 並べ替え: 項目を選び、昇順・降順を切り替える(一致順のときは向きを出さない)
class _SortBar extends StatelessWidget {
  final List<String> keys;
  final String sortKey;
  final bool desc;
  final void Function(String key, bool desc) onSort;

  const _SortBar({required this.keys, required this.sortKey, required this.desc, required this.onSort});

  @override
  Widget build(BuildContext context) {
    final mute = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('並べ替え', style: TextStyle(color: mute, fontSize: 15)),
        DropdownMenu<String>(
          key: const Key('sort-key'),
          initialSelection: sortKey,
          width: 170,
          textStyle: const TextStyle(fontSize: 16),
          inputDecorationTheme: const InputDecorationTheme(
            isDense: true,
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          onSelected: (k) => k == null ? null : onSort(k, desc),
          dropdownMenuEntries: [
            for (final k in keys) DropdownMenuEntry(value: k, label: sortName(k)),
          ],
        ),
        if (sortKey != 'match')
          SegmentedButton<bool>(
            key: const Key('sort-dir'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('昇順 ↑', style: TextStyle(fontSize: 16))),
              ButtonSegment(value: true, label: Text('降順 ↓', style: TextStyle(fontSize: 16))),
            ],
            selected: {desc},
            onSelectionChanged: (v) => onSort(sortKey, v.first),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: accent,
              selectedForegroundColor: Colors.white,
              minimumSize: const Size(0, 48),
            ),
          ),
      ]),
    );
  }
}
