import 'dart:typed_data';

import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';

class HttpTimetableRepository implements ITimetableRepository {
  HttpTimetableRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;

  @override
  Future<List<TimetableCourse>> listCourses({
    required String academicYear,
  }) async {
    final data = await _apiClient.get(
      '/api/timetable/courses',
      queryParams: {'year': academicYear},
    );
    return (data as List? ?? const [])
        .whereType<Map>()
        .map((e) => TimetableCourse.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<TimetableCourse> createCourse(TimetableCourseDraft draft) async {
    final data = await _apiClient.post(
      '/api/timetable/courses',
      body: draft.toJson(),
    );
    return TimetableCourse.fromJson(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<TimetableCourse> updateCourse(
    String courseId,
    TimetableCourseDraft draft,
  ) async {
    final data = await _apiClient.put(
      '/api/timetable/courses/$courseId',
      body: draft.toJson(),
    );
    return TimetableCourse.fromJson(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<void> deleteCourse(String courseId) async {
    await _apiClient.delete('/api/timetable/courses/$courseId');
  }

  @override
  Future<TimetableImportResult> importCourses({
    required String academicYear,
    required String filename,
    String? filePath,
    Uint8List? bytes,
  }) async {
    final Map<String, dynamic> data;
    if (bytes != null) {
      data = await _apiClient.uploadMultipartBytes(
        '/api/timetable/import',
        bytes,
        filename: filename,
        fields: {'year': academicYear},
      );
    } else if (filePath != null && filePath.isNotEmpty) {
      data = await _apiClient.uploadMultipartFile(
        '/api/timetable/import',
        filePath,
        customFileName: filename,
        fields: {'year': academicYear},
      );
    } else {
      throw ArgumentError('请选择有效的 .xlsx 文件');
    }
    return TimetableImportResult.fromJson(data);
  }

  @override
  Future<Uint8List> downloadTemplate() =>
      _apiClient.getBytes('/api/timetable/template');

  @override
  Future<AvailabilityReport> getAvailability({
    String? scope,
    required String academicYear,
    required int week,
  }) async {
    final data = await _apiClient.get(
      '/api/timetable/availability',
      queryParams: {
        if (scope != null && scope.isNotEmpty) 'scope': scope,
        'year': academicYear,
        'week': week,
      },
    );
    return AvailabilityReport.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
