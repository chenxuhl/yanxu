import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 素材数据模型与仓库。
class Material2 {
  final String id;
  final String title;
  final String author;
  final String body;
  final String annotated;
  final List<String> sentences;
  final String category;

  Material2({
    required this.id,
    required this.title,
    required this.author,
    required this.body,
    required this.annotated,
    required this.sentences,
    this.category = '',
  });
}

/// materials.json 全文 → 列表。与 parseTopics 同级严谨度：
/// 空/坏数据抛 FormatException，宁可失败也不静默加载半份素材库。
List<Material2> parseMaterials(String raw) {
  final data = jsonDecode(raw);
  if (data is! Map<String, dynamic>) {
    throw const FormatException('materials.json 顶层必须是对象');
  }
  final list = data['materials'];
  if (list is! List || list.isEmpty) {
    throw const FormatException('materials 列表为空');
  }
  return [
    for (final m in list)
      Material2(
        id: _req<String>(m, 'id'),
        title: _req<String>(m, 'title'),
        author: _req<String>(m, 'author'),
        body: _req<String>(m, 'body'),
        annotated: _req<String>(m, 'annotated'),
        sentences: m is Map<String, dynamic> && m['sentences'] is List
            ? (m['sentences'] as List).cast<String>()
            : const <String>[],
        category: m is Map<String, dynamic>
            ? (m['category'] ?? '') as String
            : '',
      ),
  ];
}

T _req<T>(dynamic item, String key) {
  if (item is! Map<String, dynamic>) {
    throw FormatException('素材必须是对象: $item');
  }
  final v = item[key];
  if (v is! T) {
    throw FormatException('素材缺字段或类型不符: $key');
  }
  return v;
}

/// 全量素材（AssetBundle 只读，一次加载）。
final materialsProvider = FutureProvider<List<Material2>>((ref) async {
  final raw = await rootBundle.loadString('assets/materials.json');
  return parseMaterials(raw);
});

/// 每日推荐：按日期对素材总数取模，同一天稳定。
Material2 dailyPick(List<Material2> all, DateTime now) {
  final day = now.year * 10000 + now.month * 100 + now.day;
  return all[day % all.length];
}

/// 找不到素材时的兜底显示模型（坏路由参数/素材被删）——全 app 唯一实现。
Material2 fallbackMaterial(String id) => Material2(
    id: id, title: id, author: '', body: '', annotated: '', sentences: const []);

/// 按 id 找素材，找不到返回兜底（永不抛 StateError）。
Material2 materialById(List<Material2> all, String id) =>
    all.firstWhere((m) => m.id == id, orElse: () => fallbackMaterial(id));
