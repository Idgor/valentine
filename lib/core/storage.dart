import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Storage {
  Storage(this.prefs, this.root);
  final SharedPreferences prefs;
  final Directory root;

  static Future<Storage> open() async {
    final prefs = await SharedPreferences.getInstance();
    final root = await getApplicationSupportDirectory();
    await root.create(recursive: true);
    return Storage(prefs, root);
  }

  File file(String relative) {
    final path = p.normalize(p.join(root.path, relative));
    if (!p.isWithin(root.path, path)) throw ArgumentError.value(relative);
    return File(path);
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  List<T> readList<T>(String key, T Function(Map<String, dynamic>) decode) {
    final result = <T>[];
    final data = prefs.get(key);
    if (data is! List) return result;
    for (final encoded in data.whereType<String>()) {
      try {
        result.add(decode(jsonDecode(encoded) as Map<String, dynamic>));
      } catch (_) {
        continue;
      }
    }
    return result;
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> data) async {
    if (!await prefs.setStringList(key, data.map(jsonEncode).toList())) {
      throw FileSystemException('Could not save $key');
    }
  }
}
