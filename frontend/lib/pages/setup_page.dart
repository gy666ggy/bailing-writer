import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bailing_writer/store/app_state.dart';

/// 服务器配置页：填写地址 + Token，测试连接并保存
class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _urlCtrl.text = app.config.serverUrl;
    _tokenCtrl.text = app.config.authToken;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final app = context.read<AppState>();
    final ok = await app.saveServerConfig(_urlCtrl.text, _tokenCtrl.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('连接成功，已保存配置')),
      );
      Navigator.pushReplacementNamed(context, '/bookshelf');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(app.syncError ?? '连接失败，请检查地址和 Token')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.auto_stories,
                            size: 56, color: theme.colorScheme.primary),
                        const SizedBox(height: 12),
                        Text('百灵写作',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text('配置你的写作服务器',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _urlCtrl,
                          decoration: const InputDecoration(
                            labelText: '服务器地址',
                            hintText: 'https://example.com',
                            prefixIcon: Icon(Icons.cloud),
                          ),
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          validator: (v) {
                            final s = v?.trim() ?? '';
                            if (s.isEmpty) return '请输入服务器地址';
                            if (!s.startsWith('http://') &&
                                !s.startsWith('https://')) {
                              return '需以 http:// 或 https:// 开头';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _tokenCtrl,
                          decoration: InputDecoration(
                            labelText: '访问 Token',
                            hintText: '后端 config.yaml 中的 auth_token',
                            prefixIcon: const Icon(Icons.key),
                            suffixIcon: IconButton(
                              icon: Icon(_obscure
                                  ? Icons.visibility_off
                                  : Icons.visibility),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          obscureText: _obscure,
                          autocorrect: false,
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? '请输入访问 Token' : null,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _loading ? null : _submit,
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : const Icon(Icons.cloud_done),
                          label: Text(_loading ? '正在连接...' : '测试连接并保存'),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline,
                                  size: 18,
                                  color: theme.colorScheme.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '单用户模式：Token 即为后端服务 config.yaml 里配置的 auth_token。配置成功后将自动同步本地数据。',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
