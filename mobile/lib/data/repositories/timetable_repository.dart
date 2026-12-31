import 'dart:typed_data';

import 'package:icephone_mobile/data/models/timetable_models.dart';

abstract class ITimetableRepository {
  Future<List<TimetableCourse>> listCourses({required String academicYear});

  Future<TimetableCourse> createCourse(TimetableCourseDraft draft);

  Future<TimetableCourse> updateCourse(
    String courseId,
    TimetableCourseDraft draft,
  );

  Future<void> deleteCourse(String courseId);

  Future<TimetableImportResult> importCourses({
    required String academicYear,
    required String filename,
    String? filePath,
    Uint8List? bytes,
  });

  Future<Uint8List> downloadTemplate();

  Future<AvailabilityReport> getAvailability({
    String? scope,
    required String academicYear,
    required int week,
  });
}
