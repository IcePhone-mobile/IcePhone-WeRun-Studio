import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/constants/app_constants.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/auth/register_view.dart';
import 'package:provider/provider.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  // 登录表单
  final _loginFormKey = GlobalKey<FormState>();
  final _loginPhoneController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  bool _loginObscurePassword = true;

  @override
  void initState() {
    super.initState();
    // 本地偏好存储恢复：自动预填上次成功登录的手机号
    final lastPhone = AppPreferences.instance.getLastPhone();
    if (lastPhone != null && lastPhone.isNotEmpty) {
      _loginPhoneController.text = lastPhone;
    }
  }

  @override
  void dispose() {
    _loginPhoneController.dispose();
    _loginPasswordController.dispose();
    super.dispose();
  }

  // 手机号格式校验 (中国大陆11位手机号)
  String? _validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '请输入手机号';
    }
    final trimmed = value.trim();
    final regex = RegExp(r'^1[3-9]\d{9}$');
    if (!regex.hasMatch(trimmed)) {
      return '请输入正确的11位手机号';
    }
    return null;
  }

  // 密码校验 (>= 6位)
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return '请输入密码';
    }
    if (value.length < 6) {
      return '密码长度不能少于6位';
    }
    return null;
  }

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;

    final authVm = context.read<AuthViewModel>();
    final success = await authVm.login(
      phone: _loginPhoneController.text.trim(),
      password: _loginPasswordController.text,
    );

    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authVm.errorMessage ?? '账号或密码错误，请核对后重试'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.watch<AuthViewModel>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Card(
                  color: Colors.transparent,
                  elevation: 0,
                  shape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 顶部品牌 Logo 与标题
                        _buildHeader(theme),
                        const SizedBox(height: 24),

                        // 标题与登录表单
                          Form(
                            key: _loginFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 标题
                                Row(
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 16,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '账号登录',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),

                                // 显式错误警示条（当登录失败或密码错误时显式高亮显示）
                                if (authVm.errorMessage != null &&
                                    authVm.errorMessage!.isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.errorContainer
                                          .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: theme.colorScheme.error
                                            .withValues(alpha: 0.4),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.error_outline_rounded,
                                          size: 18,
                                          color: theme.colorScheme.error,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            authVm.errorMessage!,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: theme.colorScheme.error,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                // 手机号输入
                                TextFormField(
                                  controller: _loginPhoneController,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: '手机号',
                                    hintText: '请输入11位手机号',
                                    prefixIcon: Icon(Icons.phone_android_rounded, size: 20),
                                  ),
                                  validator: _validatePhone,
                                  onChanged: (_) {
                                    if (authVm.errorMessage != null) {
                                      authVm.clearError();
                                    }
                                  },
                                ),
                                const SizedBox(height: 16),

                                // 密码输入
                                TextFormField(
                                  controller: _loginPasswordController,
                                  obscureText: _loginObscurePassword,
                                  decoration: InputDecoration(
                                    labelText: '密码',
                                    hintText: '请输入登录密码',
                                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _loginObscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _loginObscurePassword = !_loginObscurePassword;
                                        });
                                      },
                                    ),
                                  ),
                                  validator: _validatePassword,
                                  onChanged: (_) {
                                    if (authVm.errorMessage != null) {
                                      authVm.clearError();
                                    }
                                  },
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '若忘记密码，请联系管理员重置',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // 登录按钮
                                ElevatedButton(
                                  onPressed: authVm.isLoading ? null : _handleLogin,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                  ),
                                  child: authVm.isLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          '登 录',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 14),

                                // 下方跳转注册优雅入口
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '没有账号？',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: theme.colorScheme.secondary,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => const RegisterView(),
                                          ),
                                        );
                                      },
                                      child: const Text('新成员注册'),
                                    ),
                                  ],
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
        );
      }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      children: [
        // 标题正上方的哈工大校徽与校名素材图片
        Image.asset(
          'assets/images/hit_bg.png',
          height: 110,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),
        Text(
          AppConstants.appName,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ArtisticFont',
            fontFamilyFallback: ['serif', 'Georgia'],
            fontSize: 25,
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.italic,
            color: theme.colorScheme.primary,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}
