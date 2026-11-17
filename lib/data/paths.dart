import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// DB 里存的是录音文件名（老版本存的是绝对路径），统一取文件名按
/// 文档目录拼回，升级新版后路径仍有效。存储层的读取规则，与 db 同居 data/。
Future<String> resolveRecordingPath(String stored) async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, p.basename(stored));
}

/// 统一日期显示「M月d日 HH:mm」，全 app 唯一格式（此前 3 份拷贝 1 份不补零）。
String fmtDateTime(DateTime d) =>
    '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
