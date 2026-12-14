import 'package:icephone_mobile/data/models/user_model.dart';

class StudentMonthlyStatModel {
  final String userId;
  final String userName;
  final UserGender gender;
  final String department;
  final String studentNo;
  final String month; // e.g., '2026-10'
  final int postCount;
  final int likeReceivedCount;
  final int commentReceivedCount;
  final DateTime? lastPostTime;

  const StudentMonthlyStatModel({
    required this.userId,
    required this.userName,
    this.gender = UserGender.male,
    required this.department,
    required this.studentNo,
    required this.month,
    required this.postCount,
    required this.likeReceivedCount,
    required this.commentReceivedCount,
    this.lastPostTime,
  });

  StudentMonthlyStatModel copyWith({
    String? userId,
    String? userName,
    UserGender? gender,
    String? department,
    String? studentNo,
    String? month,
    int? postCount,
    int? likeReceivedCount,
    int? commentReceivedCount,
    DateTime? lastPostTime,
  }) {
    return StudentMonthlyStatModel(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      gender: gender ?? this.gender,
      department: department ?? this.department,
      studentNo: studentNo ?? this.studentNo,
      month: month ?? this.month,
      postCount: postCount ?? this.postCount,
      likeReceivedCount: likeReceivedCount ?? this.likeReceivedCount,
      commentReceivedCount: commentReceivedCount ?? this.commentReceivedCount,
      lastPostTime: lastPostTime ?? this.lastPostTime,
    );
  }

  factory StudentMonthlyStatModel.fromJson(Map<String, dynamic> json) {
    final rawGender = json['gender'];
    final UserGender gender = (rawGender == 2 || rawGender == 'female')
        ? UserGender.female
        : UserGender.male;

    DateTime? parsedTime;
    if (json['lastPostTime'] != null) {
      try {
        parsedTime = DateTime.parse(json['lastPostTime'].toString());
      } catch (_) {}
    }

    return StudentMonthlyStatModel(
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      gender: gender,
      department: json['department'] as String? ?? '',
      studentNo: json['studentNo'] as String? ?? '',
      month: json['month'] as String? ?? '',
      postCount: (json['postCount'] as num?)?.toInt() ?? 0,
      likeReceivedCount: (json['likeReceivedCount'] as num?)?.toInt() ?? 0,
      commentReceivedCount: (json['commentReceivedCount'] as num?)?.toInt() ?? 0,
      lastPostTime: parsedTime,
    );
  }
}
