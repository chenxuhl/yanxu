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

/// 全量素材（AssetBundle 只读，一次加载）。
final materialsProvider = FutureProvider<List<Material2>>((ref) async {
  final raw = await rootBundle.loadString('assets/materials.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return (data['materials'] as List)
      .map((m) => Material2(
            id: m['id'] as String,
            title: m['title'] as String,
            author: m['author'] as String,
            body: m['body'] as String,
            annotated: m['annotated'] as String,
            sentences: (m['sentences'] as List).cast<String>(),
            category: (m['category'] ?? '') as String,
          ))
      .toList();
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
