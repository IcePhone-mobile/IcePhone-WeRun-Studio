import 'package:icephone_mobile/data/models/user_model.dart';

class PostModel {
  final String id;
  final String authorId;
  final String authorName;
  final UserGender authorGender;
  final UserRole authorRole;
  final bool authorDepartmentLead;
  final String department;
  final String content;
  final List<String> images;
  final int likeCount;
  final bool isLiked;
  final int commentCount;
  final bool isPinned;
  final DateTime? pinnedAt;
  final DateTime createdAt;

  const PostModel({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorGender = UserGender.male,
    required this.authorRole,
    this.authorDepartmentLead = false,
    required this.department,
    required this.content,
    this.images = const [],
    this.likeCount = 0,
    this.isLiked = false,
    this.commentCount = 0,
    this.isPinned = false,
    this.pinnedAt,
    required this.createdAt,
  });

  PostModel copyWith({
    String? id,
    String? authorId,
    String? authorName,
    UserGender? authorGender,
    UserRole? authorRole,
    bool? authorDepartmentLead,
    String? department,
    String? content,
    List<String>? images,
    int? likeCount,
    bool? isLiked,
    int? commentCount,
    bool? isPinned,
    DateTime? pinnedAt,
    bool clearPinnedAt = false,
    DateTime? createdAt,
  }) {
    return PostModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorGender: authorGender ?? this.authorGender,
      authorRole: authorRole ?? this.authorRole,
      authorDepartmentLead: authorDepartmentLead ?? this.authorDepartmentLead,
      department: department ?? this.department,
      content: content ?? this.content,
      images: images ?? this.images,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      commentCount: commentCount ?? this.commentCount,
      isPinned: isPinned ?? this.isPinned,
      pinnedAt: clearPinnedAt ? null : (pinnedAt ?? this.pinnedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory PostModel.fromJson(Map<String, dynamic> json) {
    final rawGender = json['authorGender'];
    final UserGender gender = (rawGender == 2 || rawGender == 'female')
        ? UserGender.female
        : UserGender.male;

    final rawRole = json['authorRole']?.toString().toUpperCase();
    final UserRole role = (rawRole == 'TEACHER')
        ? UserRole.teacher
        : UserRole.student;

    final List<String> imgs = (json['images'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    DateTime parsedTime;
    try {
      parsedTime = json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now();
    } catch (_) {
      parsedTime = DateTime.now();
    }

    DateTime? parsedPinnedAt;
    final rawPinnedAt = json['pinnedAt'];
    if (rawPinnedAt != null) {
      try {
        parsedPinnedAt = DateTime.parse(rawPinnedAt.toString());
      } catch (_) {
        parsedPinnedAt = null;
      }
    }

    return PostModel(
      id: json['id'] as String? ?? '',
      authorId: json['authorId'] as String? ?? '',
      authorName: json['authorName'] as String? ?? '未知用户',
      authorGender: gender,
      authorRole: role,
      authorDepartmentLead: role.isStudent && json['authorDepartmentLead'] == true,
      department: role.isTeacher
          ? DepartmentConstants.teacherDept
          : DepartmentConstants.parseStudentOrganization(json['department'] as String?) ??
                DepartmentConstants.unknown,
      content: json['content'] as String? ?? '',
      images: imgs,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      isLiked: json['isLiked'] as bool? ?? false,
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      isPinned: json['isPinned'] == true || json['isPinned'] == 1,
      pinnedAt: parsedPinnedAt,
      createdAt: parsedTime,
    );
  }
}
