/// 吐字清晰近似测量（GLOSSARY Q21，2026-12-03 定案）：
/// 跟读转写结果与原文逐字比对，读对字比例 × 10 = 0-10 分。
/// 转写接口不返回置信度（SenseVoice 只出纯文本），这是现有条件下
/// 唯一零成本的近似——画像上标「近似」。读到哪算哪：读半篇不惩罚
/// （吐字量清晰度，不量完整度），转写只覆盖已读部分。
/// 算法：最长公共子序列（LCS）/ 转写长度。O(n·m)，数百字毫秒级。
class ArticulationStats {
  final int transcriptChars; // 去标点后的转写字数
  final int matchedChars; // 与原文对齐上的字数
  final double accuracy; // 0-10

  const ArticulationStats({
    required this.transcriptChars,
    required this.matchedChars,
    required this.accuracy,
  });
}

final _punct = RegExp(r'[\s，。！？；：、""''《》（）,.!?;:()<>「」…]');

String _strip(String s) => s.replaceAll(_punct, '');

ArticulationStats articulationOf(String sourceText, String transcript) {
  final src = _strip(sourceText);
  final asr = _strip(transcript);
  if (asr.isEmpty) {
    return const ArticulationStats(
        transcriptChars: 0, matchedChars: 0, accuracy: 0);
  }
  // LCS 动态规划；滚动行省内存
  var prev = List<int>.filled(asr.length + 1, 0);
  var cur = List<int>.filled(asr.length + 1, 0);
  for (var i = 1; i <= src.length; i++) {
    for (var j = 1; j <= asr.length; j++) {
      cur[j] = src[i - 1] == asr[j - 1]
          ? prev[j - 1] + 1
          : (prev[j] > cur[j - 1] ? prev[j] : cur[j - 1]);
    }
    final tmp = prev;
    prev = cur;
    cur = tmp;
    cur.asMap().forEach((k, _) => cur[k] = 0);
  }
  final matched = prev[asr.length];
  final accuracy = (matched / asr.length * 10).clamp(0.0, 10.0);
  return ArticulationStats(
    transcriptChars: asr.length,
    matchedChars: matched,
    accuracy: double.parse(accuracy.toStringAsFixed(1)),
  );
}
