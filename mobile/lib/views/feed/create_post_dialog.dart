import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:provider/provider.dart';

class CreatePostDialog extends StatefulWidget {
  const CreatePostDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreatePostDialog(),
    );
  }

  @override
  State<CreatePostDialog> createState() => _CreatePostDialogState();
}

class _CreatePostDialogState extends State<CreatePostDialog> {
  final TextEditingController _contentController = TextEditingController();
  final List<String> _selectedImages = [];
  bool _isUploading = false;

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final pickedList = await picker.pickMultiImage(
        maxWidth: 1920,
        imageQuality: 80,
      );
      if (pickedList.isNotEmpty) {
        setState(() {
          for (final item in pickedList) {
            if (_selectedImages.length < 3) {
              _selectedImages.add(item.path);
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('选择图片失败: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        imageQuality: 80,
      );
      if (picked != null) {
        setState(() {
          if (_selectedImages.length < 3) {
            _selectedImages.add(picked.path);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('拍照失败: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showImagePickerSheet() {
    if (_selectedImages.length >= 3) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('从相册选择'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickFromGallery();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('拍摄照片'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickFromCamera();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final text = _contentController.text.trim();
    if (text.isEmpty) return;

    final authVm = context.read<AuthViewModel>();
    final feedVm = context.read<FeedViewModel>();
    final user = authVm.currentUser;

    if (user != null) {
      setState(() {
        _isUploading = true;
      });

      try {
        final List<String> finalUrls = [];
        for (final imgPath in _selectedImages) {
          if (imgPath.startsWith('http://') || imgPath.startsWith('https://')) {
            finalUrls.add(imgPath);
          } else {
            final uploadedUrl = await feedVm.uploadImage(imgPath);
            if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
              finalUrls.add(uploadedUrl);
            }
          }
        }

        final success = await feedVm.publishPost(
          author: user,
          content: text,
          images: finalUrls,
        );

        if (success && mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('动态发布成功！已在组织广场同步'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('发布失败: $e'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isUploading = false;
          });
        }
      }
    }
  }

  Widget _buildImageThumbnail(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final resolved = ApiClient.instance.resolveStaticUrl(path);
      return Image.network(
        resolved,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
      );
    }
    return Image.file(
      File(path),
      width: 72,
      height: 72,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feedVm = context.watch<FeedViewModel>();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '发布组织动态',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentController,
            maxLines: 5,
            minLines: 3,
            decoration: const InputDecoration(
              hintText: '分享今天的工作、技术心得或组织动态...',
            ),
          ),
          const SizedBox(height: 14),

          // 选中的图片缩略图
          if (_selectedImages.isNotEmpty) ...[
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedImages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _buildImageThumbnail(_selectedImages[index]),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: GestureDetector(
                          onTap: _isUploading
                              ? null
                              : () {
                                  setState(() {
                                    _selectedImages.removeAt(index);
                                  });
                                },
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(2),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],

          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text('添加配图 · ${_selectedImages.length}/3'),
                onPressed: _selectedImages.length >= 3 || _isUploading
                    ? null
                    : _showImagePickerSheet,
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: (_isUploading || feedVm.isPublishing) ? null : _submit,
                child: (_isUploading || feedVm.isPublishing)
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('立即发布'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
