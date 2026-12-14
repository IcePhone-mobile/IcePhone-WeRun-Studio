import 'package:icephone_mobile/data/models/user_model.dart';

class CommentModel {
  final String id;
  final String postId;
  final String userId;
  final String userName;
  final UserGender userGender;
  final String userRole;
  final String content;
  final DateTime createdAt;

  const CommentModel({
    required this.id,
    required this.postId,
    required this.userId,
    required this.userName,
    this.userGender = UserGender.male,
    required this.userRole,
    required this.content,
    required this.createdAt,
  });

  CommentModel copyWith({
    String? id,
    String? postId,
    String? userId,
    String? userName,
    UserGender? userGender,
    String? userRole,
    String? content,
    DateTime? createdAt,
  }) {
    return CommentModel(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userGender: userGender ?? this.userGender,
      userRole: userRole ?? this.userRole,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    final rawGender = json['userGender'];
    final UserGender gender = (rawGender == 2 || rawGender == 'female')
        ? UserGender.female
        : UserGender.male;

    DateTime parsedTime;
    try {
      parsedTime = json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now();
    } catch (_) {
      parsedTime = DateTime.now();
    }

    return CommentModel(
      id: json['id'] as String? ?? '',
      postId: json['postId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '未知用户',
      userGender: gender,
      userRole: json['userRole'] as String? ?? '学生',
      content: json['content'] as String? ?? '',
      createdAt: parsedTime,
    );
  }
}
