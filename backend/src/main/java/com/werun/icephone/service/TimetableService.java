package com.werun.icephone.service;

import com.werun.icephone.dto.timetable.TimetableDTOs;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

public interface TimetableService {

    List<TimetableDTOs.CourseView> listCourses(String actorId, String academicYear);

    TimetableDTOs.CourseView createCourse(String actorId, TimetableDTOs.CourseSaveRequest request);

    TimetableDTOs.CourseView updateCourse(String actorId, String courseId, TimetableDTOs.CourseSaveRequest request);

    void deleteCourse(String actorId, String courseId);

    TimetableDTOs.ImportResultView importCourses(String actorId, String academicYear, MultipartFile file);

    byte[] buildTemplate();

    TimetableDTOs.AvailabilityReportView getAvailability(String actorId, String scope, String academicYear, Integer week);
}
