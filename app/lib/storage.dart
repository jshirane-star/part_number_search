import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// 読み込んだ品番表と、最近見た品番を端末に保存する。
class Storage {
  Future<File> _file(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  Future<Db?> loadDb() async {
    try {
      final f = await _file('kanagu_db.json');
      if (!await f.exists()) return null;
      return Db.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDb(Db db) async {
    final f = await _file('kanagu_db.json');
    await f.writeAsString(jsonEncode(db.toJson()));
  }

  Future<void> clearDb() async {
    final f = await _file('kanagu_db.json');
    if (await f.exists()) await f.delete();
  }

  Future<List<String>> loadRecent() async {
    try {
      final f = await _file('recent.json');
      if (!await f.exists()) return [];
      return (jsonDecode(await f.readAsString()) as List).cast<String>();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveRecent(List<String> r) async {
    try {
      final f = await _file('recent.json');
      await f.writeAsString(jsonEncode(r));
    } catch (_) {}
  }
}
