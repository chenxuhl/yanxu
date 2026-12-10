import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/providers.dart';
import '../services/siliconflow.dart' show kKeyPref, testApiKey;

/// 设置页：外观（主题三选一）+ 硅基流动 API key 自填（自用阶段，key 不进 APK）。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _controller = TextEditingController();
  bool _loaded = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _controller.text = prefs.getString(kKeyPref) ?? '';
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kKeyPref, _controller.text.trim());
    // 管线构造时捕获了 key（FutureProvider 单例缓存），不失效则改 key 后
    // 重试仍用旧 key——首次配 key 的用户会陷入重试死循环，只能重启
    ref.invalidate(attemptPipelineProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
    }
  }

  /// 主题切换：即时生效（provider → MaterialApp）+ 持久化（下次启动预载）。
  Future<void> _setThemeMode(ThemeMode mode) async {
    ref.read(themeModeProvider.notifier).state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kThemeModePref, themeModeRaw(mode));
  }

  /// 一键测试 key：不用跑完整流程才知道填没填对。
  Future<void> _test() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('先填 key 再测试')));
      return;
    }
    setState(() => _testing = true);
    final err = await testApiKey(key);
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err == null
            ? 'key 有效，可以开始挑战了'
            : 'key 无效：$err')));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: _loaded
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('外观', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('深色跟随系统，也可手动锁定。',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (mode, label) in const [
                      (ThemeMode.system, '跟随系统'),
                      (ThemeMode.light, '浅色'),
                      (ThemeMode.dark, '深色'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: ref.watch(themeModeProvider) == mode,
                        onSelected: (_) => _setThemeMode(mode),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('硅基流动 API Key',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('用于即兴挑战的转写与评审。key 仅保存在本机。',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  obscureText: true,
                  // 边框/底色走全局 inputDecorationTheme（audit P1-2）
                  decoration: const InputDecoration(hintText: 'sk-...'),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('保存'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _testing ? null : _test,
                      child: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Text('测试连接'),
                    ),
                  ),
                ]),
                const SizedBox(height: 24),
                // 可选中复制（audit P2 #6 短期方案）：不用手动抄网址
                SelectableText(
                  'key 获取：cloud.siliconflow.cn 登录后，左侧 API 密钥页新建。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
