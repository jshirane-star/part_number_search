import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'sample_data.dart';
import 'search_page.dart';
import 'storage.dart';

const accent = Color(0xFFFF4F00);
const ink = Color(0xFF111111);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(KanaguApp(storage: Storage()));
}

class KanaguApp extends StatelessWidget {
  /// 端末への保存。テストでは null にする。
  final Storage? storage;

  /// 最初に出すデータ。null なら保存したデータ、なければサンプル。
  final Db? initialDb;

  const KanaguApp({super.key, this.storage, this.initialDb});

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final card = dark ? const Color(0xFF1E2022) : Colors.white;
    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: b).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      surface: card,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: card,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: card,
      surfaceContainerHighest: dark ? const Color(0xFF26292D) : const Color(0xFFF6F7F8),
      outlineVariant: dark ? const Color(0xFF33363B) : const Color(0xFFCFD2D6),
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF141517) : const Color(0xFFE9EAEC),
      appBarTheme: const AppBarTheme(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
      ),
      textTheme: Typography.material2021(platform: TargetPlatform.android)
          .englishLike
          .apply(fontSizeFactor: 1.05),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: dark ? const Color(0xFF33363B) : const Color(0xFFCFD2D6)),
        ),
      ),
      dividerColor: dark ? const Color(0xFF33363B) : const Color(0xFFCFD2D6),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '金具の品番検索',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      locale: const Locale('ja'),
      home: SearchPage(storage: storage, initialDb: initialDb ?? makeSample(), loadSaved: initialDb == null),
    );
  }
}
