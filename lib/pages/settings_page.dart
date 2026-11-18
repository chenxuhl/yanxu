import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/siliconflow.dart' show kKeyPref;

/// 设置页：硅基流动 API key 自填（自用阶段，key 不进 APK）。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _controller = TextEditingController();
  bool _loaded = false;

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
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存')));
    }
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
                Text('硅基流动 API Key',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('用于即兴挑战的转写与评审。key 仅保存在本机。',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'sk-...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _save,
                  child: const Text('保存'),
                ),
                const SizedBox(height: 24),
                Text(
                  'key 获取：cloud.siliconflow.cn 登录后，左侧 API 密钥页新建。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
