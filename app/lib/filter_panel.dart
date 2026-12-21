import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// 絞り込み条件(ボタンと寸法の範囲)。ボタンには、選んだときの件数を出す。
class FilterPanel extends StatelessWidget {
  final SearchResult result;
  final Selection selected;
  final Map<String, TextEditingController> dimControllers;
  final void Function(String facet, Object? value) onSelect;
  final ValueChanged<String> onDimChanged;

  const FilterPanel({
    super.key,
    required this.result,
    required this.selected,
    required this.dimControllers,
    required this.onSelect,
    required this.onDimChanged,
  });

  static const _mainDims = ['HEX', 'L'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = theme.dividerColor;
    final mute = theme.colorScheme.onSurfaceVariant;

    Widget heading(String t, [String? unit]) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            if (unit != null) Text(unit, style: TextStyle(color: mute, fontSize: 13)),
          ]),
        );

    Widget chip({required String label, int? count, required bool on, required VoidCallback? onTap, Key? key}) {
      final cs = theme.colorScheme;
      return ChoiceChip(
        key: key,
        showCheckmark: false,
        selected: on,
        onSelected: onTap == null ? null : (_) => onTap(),
        selectedColor: cs.primary,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        label: Text.rich(TextSpan(children: [
          TextSpan(text: label, style: TextStyle(fontSize: 16, color: on ? cs.onPrimary : null)),
          if (count != null)
            TextSpan(
              text: '  $count',
              style: TextStyle(fontSize: 13, color: on ? const Color(0xFFFFE2D4) : mute),
            ),
        ])),
      );
    }

    final groups = <Widget>[];
    for (final f in facets) {
      final opts = result.options[f.id];
      if (opts == null || opts.isEmpty) continue;
      final cur = selected[f.id] ?? const <Object>{};
      groups.add(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading(f.title, f.unit),
        Wrap(spacing: 6, runSpacing: 6, children: [
          chip(key: Key('chip-${f.id}-すべて'), label: 'すべて', on: cur.isEmpty, onTap: () => onSelect(f.id, null)),
          for (final o in opts)
            chip(
              key: Key('chip-${f.id}-${f.labelOf(o.key)}'),
              label: f.labelOf(o.key),
              count: o.value,
              on: cur.contains(o.key),
              onTap: o.value == 0 && !cur.contains(o.key) ? null : () => onSelect(f.id, o.key),
            ),
        ]),
      ]));
    }

    Widget dimRow(String d) {
      final st = result.dimStats[d];
      if (st == null) return const SizedBox.shrink();
      InputDecoration deco(String hint) => InputDecoration(
            hintText: hint,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          );
      Widget field(int i) => Expanded(
            child: TextField(
              key: Key('dim-$d-$i'),
              controller: dimControllers['$d.$i'],
              // signed: true にすると、小数点キーを出さない一部のキーボードでも「.」が出る
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9０-９.,．，、]'))],
              style: const TextStyle(fontSize: 18),
              decoration: deco(i == 0 ? '以上' : '以下'),
              onChanged: (_) => onDimChanged(d),
            ),
          );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(width: 64, child: Text(d, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
            field(0),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('〜')),
            field(1),
          ]),
          Padding(
            padding: const EdgeInsets.only(left: 64, top: 2),
            child: Text('${fmt(st.$1)}〜${fmt(st.$2)} mm・${st.$3}品番に値あり',
                style: TextStyle(fontSize: 13, color: mute)),
          ),
        ]),
      );
    }

    final others = dims.where((d) => !_mainDims.contains(d) && result.dimStats.containsKey(d)).toList();
    final othersOn = others.any((d) =>
        dimControllers['$d.0']!.text.isNotEmpty || dimControllers['$d.1']!.text.isNotEmpty);

    groups.add(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('寸法', 'mm'),
      for (final d in _mainDims) dimRow(d),
      if (others.isNotEmpty)
        Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            initiallyExpanded: othersOn,
            title: Text('ほかの寸法 (${others.take(4).join('・')} など)',
                style: TextStyle(fontSize: 15, color: mute)),
            children: [for (final d in others) dimRow(d)],
          ),
        ),
    ]));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) Divider(color: line, height: 1),
        Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: groups[i]),
      ],
    ]);
  }
}

/// 「条件をすべて消す」。条件の枠のいちばん上に置き、条件をスクロールしても動かない。
/// 選んでいる条件の数を出し、何も選んでいないときは押せない。
class ResetBar extends StatelessWidget {
  final int activeCount;
  final VoidCallback onReset;
  const ResetBar({super.key, required this.activeCount, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = activeCount > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton(
          key: const Key('reset'),
          onPressed: on ? onReset : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.primary,
            side: BorderSide(color: on ? cs.primary : Theme.of(context).dividerColor),
          ),
          child: Text(on ? '条件をすべて消す ($activeCount)' : '条件をすべて消す',
              style: TextStyle(fontSize: 16, fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
        ),
      ),
    );
  }
}
