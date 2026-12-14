import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:provider/provider.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _registerFormKey = GlobalKey<FormState>();
  final _registerPhoneController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerNameController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerNumberController = TextEditingController();
  bool _registerObscurePassword = true;

  UserGender _registerGender = UserGender.male;
  UserRole _registerRole = UserRole.student;
  String _registerOrg = DepartmentConstants.weRun;
  String _registerSubDept = DepartmentConstants.weRunSubDepartments.first;

  @override
  void dispose() {
    _registerPhoneController.dispose();
    _registerPasswordController.dispose();
    _registerNameController.dispose();
    _registerEmailController.dispose();
    _registerNumberController.dispose();
    super.dispose();
  }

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

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return '请输入密码';
    }
    if (value.length < 6) {
      return '密码长度不能少于6位';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final trimmed = value.trim();
    final regex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[a-zA-Z]{2,}$');
    if (!regex.hasMatch(trimmed)) {
      return '请输入有效的邮箱地址';
    }
    return null;
  }

  Future<void> _handleRegister() async {
    if (!_registerFormKey.currentState!.validate()) return;

    final authVm = context.read<AuthViewModel>();
    final success = await authVm.register(
      phone: _registerPhoneController.text.trim(),
      password: _registerPasswordController.text,
      name: _registerNameController.text.trim(),
      gender: _registerGender,
      email: _registerEmailController.text.trim().isNotEmpty
          ? _registerEmailController.text.trim()
          : null,
      role: _registerRole,
      organization: _registerRole == UserRole.student ? _registerOrg : null,
      subDepartment: _registerRole == UserRole.student ? _registerSubDept : null,
      number: _registerRole == UserRole.student &&
              _registerNumberController.text.trim().isNotEmpty
          ? _registerNumberController.text.trim()
          : null,
    );

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('注册成功，欢迎加入【${authVm.currentUser?.department}】！'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        // 如果注册成功并自动登录，由于外部 Consumer<AuthViewModel> 会切换到 MainShellView，pop 回退即可
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authVm.errorMessage ?? '注册失败，请稍后重试'),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.watch<AuthViewModel>();
    final isStudent = _registerRole == UserRole.student;
    final availableSubDepts = DepartmentConstants.getSubDepartments(_registerOrg);

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                color: Colors.transparent,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  side: BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
                  child: Form(
                    key: _registerFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 顶部哈工大校徽校名图片
                        Image.asset(
                          'assets/images/hit_bg.png',
                          height: 100,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '创建您的成员档案，开启组织协同与学术交流',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 24),

                            // 手机号
                            TextFormField(
                              controller: _registerPhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: '手机号',
                                hintText: '用于登录识别',
                                prefixIcon: Icon(Icons.phone_android_rounded, size: 20),
                              ),
                              validator: _validatePhone,
                            ),
                            const SizedBox(height: 14),

                            // 密码
                            TextFormField(
                              controller: _registerPasswordController,
                              obscureText: _registerObscurePassword,
                              decoration: InputDecoration(
                                labelText: '密码',
                                hintText: '至少6位常用字符',
                                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _registerObscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _registerObscurePassword = !_registerObscurePassword;
                                    });
                                  },
                                ),
                              ),
                              validator: _validatePassword,
                            ),
                            const SizedBox(height: 14),

                            // 姓名
                            TextFormField(
                              controller: _registerNameController,
                              decoration: const InputDecoration(
                                labelText: '姓名',
                                hintText: '真实姓名，末字将作为固定头像',
                                prefixIcon: Icon(Icons.badge_outlined, size: 20),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) return '请输入姓名';
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),

                            // 性别
                            Row(
                              children: [
                                Text(
                                  '性别',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: SegmentedButton<UserGender>(
                                    segments: [
                                      ButtonSegment(
                                        value: UserGender.male,
                                        label: const Text('男'),
                                        icon: Icon(
                                          Icons.male_rounded,
                                          color: AppTheme.maleAvatarText,
                                          size: 18,
                                        ),
                                      ),
                                      ButtonSegment(
                                        value: UserGender.female,
                                        label: const Text('女'),
                                        icon: Icon(
                                          Icons.female_rounded,
                                          color: AppTheme.femaleAvatarText,
                                          size: 18,
                                        ),
                                      ),
                                    ],
                                    selected: {_registerGender},
                                    onSelectionChanged: (newVal) {
                                      setState(() {
                                        _registerGender = newVal.first;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // 邮箱
                            TextFormField(
                              controller: _registerEmailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: '邮箱',
                                hintText: '组织通知与认证邮箱',
                                prefixIcon: Icon(Icons.email_outlined, size: 20),
                              ),
                              validator: _validateEmail,
                            ),
                            const SizedBox(height: 14),

                            // 身份角色
                            Row(
                              children: [
                                Text(
                                  '身份',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: SegmentedButton<UserRole>(
                                    segments: const [
                                      ButtonSegment(
                                        value: UserRole.student,
                                        label: Text('学生'),
                                        icon: Icon(Icons.school_outlined, size: 18),
                                      ),
                                      ButtonSegment(
                                        value: UserRole.teacher,
                                        label: Text('教师'),
                                        icon: Icon(Icons.co_present_outlined, size: 18),
                                      ),
                                    ],
                                    selected: {_registerRole},
                                    onSelectionChanged: (newVal) {
                                      setState(() {
                                        _registerRole = newVal.first;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // 学生组织分类选择
                            if (isStudent) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                    width: 0.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.diversity_3_outlined,
                                          size: 16,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '学生组织分类',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // 一级组织
                                    Row(
                                      children: [
                                        const Text('所属组织', style: TextStyle(fontSize: 12)),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: SegmentedButton<String>(
                                            segments: const [
                                              ButtonSegment(
                                                value: DepartmentConstants.weRun,
                                                label: Text('WeRun'),
                                              ),
                                              ButtonSegment(
                                                value: DepartmentConstants.icePhone,
                                                label: Text('IcePhone'),
                                              ),
                                            ],
                                            selected: {_registerOrg},
                                            onSelectionChanged: (val) {
                                              setState(() {
                                                _registerOrg = val.first;
                                                _registerSubDept = DepartmentConstants
                                                    .getSubDepartments(_registerOrg)
                                                    .first;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // 二级部门
                                    Row(
                                      children: [
                                        const Text('二级部门', style: TextStyle(fontSize: 12)),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: SegmentedButton<String>(
                                            segments: availableSubDepts.map((d) {
                                              return ButtonSegment(
                                                value: d,
                                                label: Text(d),
                                              );
                                            }).toList(),
                                            selected: {_registerSubDept},
                                            onSelectionChanged: (val) {
                                              setState(() {
                                                _registerSubDept = val.first;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // 学号（仅学生端显示，可空，无 hintText）
                            if (isStudent) ...[
                              TextFormField(
                                controller: _registerNumberController,
                                decoration: const InputDecoration(
                                  labelText: '学号',
                                  prefixIcon: Icon(Icons.pin_outlined, size: 20),
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                            const SizedBox(height: 10),

                            // 立即注册并登录按钮
                            ElevatedButton(
                              onPressed: authVm.isLoading ? null : _handleRegister,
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
                                  : const Text('立即注册并登录', style: TextStyle(fontSize: 15)),
                            ),
                            const SizedBox(height: 16),

                            // 返回登录入口
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '已有账号？',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.secondary,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('立即登录'),
                                ),
                              ],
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
