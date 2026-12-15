import 'package:flutter/material.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:provider/provider.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthViewModel auth) async {
    if (auth.isLoading || !_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final notice = await auth.changePassword(
      currentPassword: _current.text,
      newPassword: _next.text,
    );
    if (!mounted) return;
    if (notice != null || !auth.isLoggedIn) navigator.pop();
    if (notice != null) messenger.showSnackBar(SnackBar(content: Text(notice)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final theme = Theme.of(context);
    final busy = auth.isLoading;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: const Text('重置密码'),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('重置后，你的所有设备都会退出登录。'),
              const SizedBox(height: 16),
              _passwordField(
                _current,
                '当前密码',
                busy,
                (value) =>
                    value == null || value.trim().isEmpty ? '请输入当前密码' : null,
              ),
              const SizedBox(height: 12),
              _passwordField(_next, '新密码', busy, (value) {
                final error = auth.validateNewPassword(value ?? '');
                if (error != null) return error;
                return value == _current.text ? '新密码不能与当前密码相同' : null;
              }),
              const SizedBox(height: 12),
              _passwordField(
                _confirm,
                '确认新密码',
                busy,
                (value) => value != _next.text ? '两次输入的新密码不一致' : null,
              ),
              if (auth.errorMessage case final String error) ...[
                const SizedBox(height: 12),
                Text(
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: busy || !auth.isLoggedIn ? null : () => _submit(auth),
            child: Text(busy ? '处理中…' : '确认重置'),
          ),
        ],
      ),
    );
  }

  Widget _passwordField(
    TextEditingController controller,
    String label,
    bool busy,
    FormFieldValidator<String> validate,
  ) {
    return TextFormField(
      controller: controller,
      enabled: !busy,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(labelText: label, errorMaxLines: 3),
      validator: validate,
    );
  }
}
