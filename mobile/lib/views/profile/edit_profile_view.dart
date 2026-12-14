import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:provider/provider.dart';

class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  late UserGender _gender;
  String? _organization;
  String? _subDepartment;
  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final user = context.read<AuthViewModel>().currentUser;
      if (user != null) {
        _nameController = TextEditingController(text: user.name);
        _bioController = TextEditingController(text: user.bio ?? '');
        _emailController = TextEditingController(text: user.email ?? '');
        _phoneController = TextEditingController(text: user.phone);
        _gender = user.gender;
        _organization = user.organization ?? DepartmentConstants.weRun;
        _subDepartment = user.subDepartment ??
            DepartmentConstants.getSubDepartments(_organization!).first;
      } else {
        _nameController = TextEditingController();
        _bioController = TextEditingController();
        _emailController = TextEditingController();
        _phoneController = TextEditingController();
        _gender = UserGender.male;
        _organization = DepartmentConstants.weRun;
        _subDepartment = DepartmentConstants.weRunSubDepartments.first;
      }
      _isInitialized = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final regex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[a-zA-Z]{2,}$');
    if (!regex.hasMatch(value.trim())) {
      return '请输入有效的邮箱地址';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) return '请输入手机号';
    final regex = RegExp(r'^1[3-9]\d{9}$');
    if (!regex.hasMatch(value.trim())) {
      return '请输入正确的11位手机号';
    }
    return null;
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final authVm = context.read<AuthViewModel>();
    final isStudent = authVm.currentUser?.role == UserRole.student;

    final bioText = _bioController.text.trim();
    final emailText = _emailController.text.trim();

    final success = await authVm.updateProfile(
      name: _nameController.text.trim(),
      bio: bioText.isNotEmpty ? bioText : null,
      clearBio: bioText.isEmpty,
      email: emailText.isNotEmpty ? emailText : null,
      clearEmail: emailText.isEmpty,
      phone: _phoneController.text.trim(),
      gender: _gender,
      organization: isStudent ? _organization : null,
      subDepartment: isStudent ? _subDepartment : null,
    );

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('个人资料已成功保存'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authVm.errorMessage ?? '保存失败，请重试'),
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
    final user = authVm.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isStudent = user.role == UserRole.student;
    final availableSubDepts = _organization != null
        ? DepartmentConstants.getSubDepartments(_organization!)
        : <String>[];

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('更改个人信息'),
        actions: [
          TextButton(
            onPressed: authVm.isLoading ? null : _handleSave,
            child: authVm.isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    '保存',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 实时头像预览卡片
              Center(
                child: Column(
                  children: [
                    AppAvatar(
                      name: _nameController.text.isNotEmpty
                          ? _nameController.text
                          : user.name,
                      gender: _gender,
                      size: 72,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '头像根据姓名末字与性别自动生成',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 姓名输入
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: '姓名',
                  hintText: '真实姓名',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                ),
                onChanged: (_) => setState(() {}),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return '姓名不能为空';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 性别切换
              Row(
                children: [
                  Text(
                    '性别',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 16),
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
                      selected: {_gender},
                      onSelectionChanged: (newVal) {
                        setState(() {
                          _gender = newVal.first;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 个人简介
              TextFormField(
                controller: _bioController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '个人简介',
                  hintText: '写点什么介绍自己...',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 40),
                    child: Icon(Icons.description_outlined, size: 20),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 手机号
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: '联系电话',
                  hintText: '11位手机号码',
                  prefixIcon: Icon(Icons.phone_android_rounded, size: 20),
                ),
                validator: _validatePhone,
              ),
              const SizedBox(height: 16),

              // 邮箱
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: '联系邮箱',
                  hintText: '接收通知与动态提醒',
                  prefixIcon: Icon(Icons.email_outlined, size: 20),
                ),
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),

              // 学生所属部门分类修改
              if (isStudent) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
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
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '学生组织与部门设置',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 所属组织
                      Row(
                        children: [
                          const Text('所属组织', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 12),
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
                              selected: {_organization ?? DepartmentConstants.weRun},
                              onSelectionChanged: (val) {
                                setState(() {
                                  _organization = val.first;
                                  _subDepartment = DepartmentConstants
                                      .getSubDepartments(_organization!)
                                      .first;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 二级部门
                      Row(
                        children: [
                          const Text('二级方向', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SegmentedButton<String>(
                              segments: availableSubDepts.map((d) {
                                return ButtonSegment(
                                  value: d,
                                  label: Text(d),
                                );
                              }).toList(),
                              selected: {
                                availableSubDepts.contains(_subDepartment)
                                    ? _subDepartment!
                                    : (availableSubDepts.isNotEmpty
                                        ? availableSubDepts.first
                                        : '')
                              },
                              onSelectionChanged: (val) {
                                setState(() {
                                  _subDepartment = val.first;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 角色与工号（只读展示）
              Card(
                color: theme.colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isStudent ? '学号' : '教工号',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                      Text(
                        user.number ?? '未登记',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 保存按钮
              ElevatedButton(
                onPressed: authVm.isLoading ? null : _handleSave,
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
                        '保存更改',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
  );
}
}
