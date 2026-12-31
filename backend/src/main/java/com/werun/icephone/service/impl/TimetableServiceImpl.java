package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.timetable.TimetableDTOs;
import com.werun.icephone.entity.TimetableCourseEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.TimetableCourseMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.TimetableService;
import com.werun.icephone.service.timetable.TimetableMatrixParser;
import com.werun.icephone.service.timetable.TimetableXlsxUtil;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class TimetableServiceImpl implements TimetableService {

    public static final List<String> ACADEMIC_YEARS = List.of("2025-2026", "2026-2027", "2027-2028");
    public static final String DEFAULT_YEAR = "2026-2027";
    public static final int DEFAULT_WEEK = 12;
    public static final int WEEK_COUNT = 30;
    public static final int MAX_IMPORT_ROWS = 200;

    public static final List<String> DAYS = List.of("周一", "周二", "周三", "周四", "周五", "周六", "周日");
    public static final List<String> SLOTS = List.of("1-2", "3-4", "5-6", "7-8", "9-10", "11-12");
    private static final List<String> HEADERS = List.of("课程名称", "星期", "节次", "周次", "地点");
    private static final List<String> DEPARTMENTS = List.of("IcePhone", "WeRun");
    private static final List<String> ALL_SCOPES = List.of("all", "IcePhone", "WeRun");

    private static final Pattern WEEK_PART = Pattern.compile("^(\\d{1,2})(?:\\s*-\\s*(\\d{1,2}))?$");

    private final TimetableCourseMapper courseMapper;
    private final UserMapper userMapper;

    @Override
    @Transactional(readOnly = true)
    public List<TimetableDTOs.CourseView> listCourses(String actorId, String academicYear) {
        UserEntity actor = requireTimetableOwner(actorId);
        String year = normalizeYearOrDefault(academicYear);
        List<TimetableCourseEntity> entities = courseMapper.selectList(
                new LambdaQueryWrapper<TimetableCourseEntity>()
                        .eq(TimetableCourseEntity::getUserId, actor.getId())
                        .eq(TimetableCourseEntity::getAcademicYear, year)
                        .orderByAsc(TimetableCourseEntity::getCreateTime));
        return entities.stream().map(this::toView).toList();
    }

    @Override
    @Transactional
    public TimetableDTOs.CourseView createCourse(String actorId, TimetableDTOs.CourseSaveRequest request) {
        UserEntity actor = lockTimetableOwner(actorId);
        NormalizedCourse candidate = normalizeCourse(
                request.getCourseName(), request.getDayOfWeek(), request.getSlotCode(),
                request.getWeeks(), request.getPlace());
        String year = normalizeYearStrict(request.getAcademicYear());

        List<TimetableCourseEntity> existing = loadUserYearCourses(actor.getId(), year);
        checkConflicts(existing, List.of(new CandidateWithLabel("", candidate)), null);

        TimetableCourseEntity entity = TimetableCourseEntity.builder()
                .userId(actor.getId())
                .academicYear(year)
                .courseName(candidate.courseName())
                .dayOfWeek(candidate.dayOfWeek())
                .slotCode(candidate.slotCode())
                .weeks(joinWeeks(candidate.weeks()))
                .place(candidate.place())
                .build();
        courseMapper.insert(entity);
        return toView(entity);
    }

    @Override
    @Transactional
    public TimetableDTOs.CourseView updateCourse(String actorId, String courseId,
                                                 TimetableDTOs.CourseSaveRequest request) {
        UserEntity actor = lockTimetableOwner(actorId);
        TimetableCourseEntity entity = courseMapper.selectById(courseId);
        if (entity == null) {
            throw new BusinessException(404, "课程不存在");
        }
        if (!Objects.equals(entity.getUserId(), actor.getId())) {
            throw new BusinessException(403, "无权修改他人的课程");
        }
        NormalizedCourse candidate = normalizeCourse(
                request.getCourseName(), request.getDayOfWeek(), request.getSlotCode(),
                request.getWeeks(), request.getPlace());
        String year = normalizeYearStrict(request.getAcademicYear());

        List<TimetableCourseEntity> existing = loadUserYearCourses(actor.getId(), year);
        checkConflicts(existing, List.of(new CandidateWithLabel("", candidate)), entity.getId());

        entity.setAcademicYear(year);
        entity.setCourseName(candidate.courseName());
        entity.setDayOfWeek(candidate.dayOfWeek());
        entity.setSlotCode(candidate.slotCode());
        entity.setWeeks(joinWeeks(candidate.weeks()));
        entity.setPlace(candidate.place());
        courseMapper.updateById(entity);
        return toView(entity);
    }

    @Override
    @Transactional
    public void deleteCourse(String actorId, String courseId) {
        UserEntity actor = lockTimetableOwner(actorId);
        TimetableCourseEntity entity = courseMapper.selectById(courseId);
        if (entity == null) {
            throw new BusinessException(404, "课程不存在");
        }
        if (!Objects.equals(entity.getUserId(), actor.getId())) {
            throw new BusinessException(403, "无权删除他人的课程");
        }
        courseMapper.deleteById(courseId);
    }

    @Override
    @Transactional
    public TimetableDTOs.ImportResultView importCourses(String actorId, String academicYear, MultipartFile file) {
        UserEntity actor = lockTimetableOwner(actorId);
        String year = normalizeYearStrict(academicYear);
        if (file == null || file.isEmpty()) {
            throw new BusinessException(400, "请选择有效的 .xlsx 或 .csv 文件");
        }
        String originalName = file.getOriginalFilename() == null
                ? "" : file.getOriginalFilename().toLowerCase(Locale.ROOT);
        boolean isXlsx = originalName.endsWith(".xlsx");
        boolean isCsv = originalName.endsWith(".csv");
        if (!isXlsx && !isCsv) {
            throw new BusinessException(400, "仅支持上传 .xlsx 或 .csv 格式文件");
        }
        if (file.getSize() > TimetableXlsxUtil.MAX_FILE_SIZE_BYTES) {
            throw new BusinessException(400, "文件超过 1 MB，请删减后重试");
        }

        List<List<String>> rows;
        try {
            rows = isCsv
                    ? TimetableXlsxUtil.readCsvRows(file.getBytes())
                    : TimetableXlsxUtil.readFirstSheetRows(file.getInputStream());
        } catch (IOException e) {
            throw new BusinessException(400, "读取上传文件失败");
        }

        // 自动识别教务系统二维矩阵课表 或 标准五列表格模板
        List<CandidateWithLabel> candidates = TimetableMatrixParser.isMatrixFormat(rows)
                ? parseMatrixRows(rows)
                : parseAndValidateRows(rows);
        List<TimetableCourseEntity> existing = loadUserYearCourses(actor.getId(), year);
        checkConflicts(existing, candidates, null);

        for (CandidateWithLabel item : candidates) {
            NormalizedCourse c = item.course();
            courseMapper.insert(TimetableCourseEntity.builder()
                    .userId(actor.getId())
                    .academicYear(year)
                    .courseName(c.courseName())
                    .dayOfWeek(c.dayOfWeek())
                    .slotCode(c.slotCode())
                    .weeks(joinWeeks(c.weeks()))
                    .place(c.place())
                    .build());
        }
        return TimetableDTOs.ImportResultView.builder()
                .academicYear(year)
                .importedCount(candidates.size())
                .build();
    }

    @Override
    public byte[] buildTemplate() {
        return TimetableXlsxUtil.buildTemplate();
    }

    @Override
    @Transactional(readOnly = true)
    public TimetableDTOs.AvailabilityReportView getAvailability(String actorId, String scope,
                                                                String academicYear, Integer week) {
        UserEntity actor = requireActor(actorId);
        String year = normalizeYearOrDefault(academicYear);
        int targetWeek = week == null ? DEFAULT_WEEK : week;
        if (targetWeek < 1 || targetWeek > WEEK_COUNT) {
            throw new BusinessException(400, "教学周须在 1–30 之间");
        }

        // 所有已登录成员均可查看并切换全部/IcePhone/WeRun；学生默认看本部门，教师默认看全部。
        String resolvedScope = resolveAvailabilityScope(actor, scope);

        List<UserEntity> students = userMapper.selectList(
                        new LambdaQueryWrapper<UserEntity>()
                                .eq(UserEntity::getRole, "STUDENT"))
                .stream()
                .filter(u -> DEPARTMENTS.contains(u.getOrganization())
                        && ("all".equals(resolvedScope) || Objects.equals(resolvedScope, u.getOrganization())))
                .toList();

        int total = students.size();
        Set<String> memberIds = students.stream().map(UserEntity::getId).collect(Collectors.toSet());
        Map<String, List<TimetableCourseEntity>> coursesByUser = new HashMap<>();
        if (!memberIds.isEmpty()) {
            List<TimetableCourseEntity> allCourses = courseMapper.selectList(
                    new LambdaQueryWrapper<TimetableCourseEntity>()
                            .eq(TimetableCourseEntity::getAcademicYear, year)
                            .in(TimetableCourseEntity::getUserId, memberIds));
            for (TimetableCourseEntity course : allCourses) {
                coursesByUser.computeIfAbsent(course.getUserId(), k -> new ArrayList<>()).add(course);
            }
        }

        int recorded = 0;
        Map<String, Integer> occupiedCounts = new HashMap<>();
        for (String memberId : memberIds) {
            List<TimetableCourseEntity> courses = coursesByUser.getOrDefault(memberId, List.of());
            if (courses.isEmpty()) {
                continue;
            }
            recorded++;
            Set<String> busyKeys = new HashSet<>();
            for (TimetableCourseEntity course : courses) {
                if (parseStoredWeeks(course.getWeeks()).contains(targetWeek)) {
                    busyKeys.add(course.getDayOfWeek() + "/" + course.getSlotCode());
                }
            }
            for (String key : busyKeys) {
                occupiedCounts.merge(key, 1, Integer::sum);
            }
        }

        int unknown = total - recorded;
        List<TimetableDTOs.AvailabilityCellView> cells = new ArrayList<>(DAYS.size() * SLOTS.size());
        for (String slot : SLOTS) {
            for (String day : DAYS) {
                int busy = occupiedCounts.getOrDefault(day + "/" + slot, 0);
                int free = recorded - busy;
                String status;
                if (unknown > 0 || total == 0) {
                    status = "unknown";
                } else if (busy == 0) {
                    status = "common";
                } else if (free > 0) {
                    status = "partial";
                } else {
                    status = "busy";
                }
                cells.add(TimetableDTOs.AvailabilityCellView.builder()
                        .dayOfWeek(day)
                        .slotCode(slot)
                        .free(free)
                        .busy(busy)
                        .unknown(unknown)
                        .status(status)
                        .build());
            }
        }

        return TimetableDTOs.AvailabilityReportView.builder()
                .scope(resolvedScope)
                .academicYear(year)
                .week(targetWeek)
                .total(total)
                .recorded(recorded)
                .unknown(unknown)
                .availableScopes(ALL_SCOPES)
                .cells(cells)
                .build();
    }

    // ------------------------------------------------------------------ 校验与转换

    private List<CandidateWithLabel> parseMatrixRows(List<List<String>> rows) {
        List<TimetableMatrixParser.ParsedCourse> parsed = TimetableMatrixParser.parse(rows);
        if (parsed.size() > MAX_IMPORT_ROWS) {
            throw new BusinessException(400, "单次导入最多支持 " + MAX_IMPORT_ROWS + " 条课程安排");
        }
        List<CandidateWithLabel> candidates = new ArrayList<>(parsed.size());
        for (TimetableMatrixParser.ParsedCourse item : parsed) {
            try {
                NormalizedCourse normalized = normalizeCourse(
                        item.courseName(),
                        item.dayOfWeek(),
                        item.slotCode(),
                        formatWeeksText(item.weeks()),
                        item.place());
                candidates.add(new CandidateWithLabel(item.sourceHint(), normalized));
            } catch (BusinessException e) {
                throw new BusinessException(400, item.sourceHint() + "：" + e.getMessage());
            }
        }
        return candidates;
    }

    private List<CandidateWithLabel> parseAndValidateRows(List<List<String>> rows) {
        if (rows.isEmpty()) {
            throw new BusinessException(400, "Excel 中没有可读取的表头");
        }
        List<String> heading = rows.get(0);
        for (int i = 0; i < 4; i++) {
            String cell = i < heading.size() ? cleanText(heading.get(i)) : "";
            if (!HEADERS.get(i).equals(cell)) {
                throw new BusinessException(400,
                        "未识别课表格式：请上传教务系统二维课表，或表头为「课程名称、星期、节次、周次、地点」的模板");
            }
        }
        if (heading.size() > 4 && StringUtils.hasText(heading.get(4))
                && !HEADERS.get(4).equals(cleanText(heading.get(4)))) {
            throw new BusinessException(400, "表头应为：课程名称、星期、节次、周次、地点（地点列可省略）");
        }
        for (int i = 5; i < heading.size(); i++) {
            if (StringUtils.hasText(heading.get(i))) {
                throw new BusinessException(400, "请删除模板之外的列");
            }
        }

        List<List<String>> dataRows = rows.subList(1, rows.size());
        if (dataRows.size() > MAX_IMPORT_ROWS) {
            throw new BusinessException(400, "模板最多支持 " + MAX_IMPORT_ROWS + " 行课程");
        }

        List<CandidateWithLabel> candidates = new ArrayList<>();
        for (int i = 0; i < dataRows.size(); i++) {
            List<String> cells = dataRows.get(i);
            if (cells.stream().noneMatch(StringUtils::hasText)) {
                continue;
            }
            int excelRow = i + 2;
            String label = "第 " + excelRow + " 行";
            for (int c = 5; c < cells.size(); c++) {
                if (StringUtils.hasText(cells.get(c))) {
                    throw new BusinessException(400, label + "：请删除模板之外的列");
                }
            }
            try {
                String name = cells.size() > 0 ? cells.get(0) : "";
                String day = cells.size() > 1 ? cells.get(1) : "";
                String slot = cells.size() > 2 ? cells.get(2) : "";
                String weeks = cells.size() > 3 ? cells.get(3) : "";
                String place = cells.size() > 4 ? cells.get(4) : "";
                candidates.add(new CandidateWithLabel(label, normalizeCourse(name, day, slot, weeks, place)));
            } catch (BusinessException e) {
                throw new BusinessException(400, label + "：" + e.getMessage());
            }
        }
        if (candidates.isEmpty()) {
            throw new BusinessException(400, "Excel 中没有可导入的课程");
        }
        return candidates;
    }

    private void checkConflicts(List<TimetableCourseEntity> existing,
                                List<CandidateWithLabel> candidates,
                                String excludeCourseId) {
        Map<String, String> occupied = new HashMap<>();
        for (TimetableCourseEntity course : existing) {
            if (excludeCourseId != null && excludeCourseId.equals(course.getId())) {
                continue;
            }
            for (Integer week : parseStoredWeeks(course.getWeeks())) {
                occupied.put(slotKey(course.getDayOfWeek(), course.getSlotCode(), week), course.getCourseName());
            }
        }
        for (CandidateWithLabel item : candidates) {
            NormalizedCourse c = item.course();
            for (Integer week : c.weeks()) {
                String key = slotKey(c.dayOfWeek(), c.slotCode(), week);
                if (occupied.containsKey(key)) {
                    String prefix = StringUtils.hasText(item.label()) ? item.label() + "：" : "";
                    throw new BusinessException(400,
                            prefix + "第 " + week + " 周" + c.dayOfWeek() + " " + c.slotCode()
                                    + " 节已安排「" + occupied.get(key) + "」");
                }
                occupied.put(key, c.courseName());
            }
        }
    }

    private NormalizedCourse normalizeCourse(String rawName, String rawDay, String rawSlot,
                                             String rawWeeks, String rawPlace) {
        String name = cleanText(rawName);
        String day = cleanText(rawDay);
        String slot = normalizeDash(cleanText(rawSlot));
        String place = cleanText(rawPlace);

        if (!StringUtils.hasText(name) || name.length() > 40) {
            throw new BusinessException(400, "课程名称必填，最多 40 个字符");
        }
        rejectControlChars(name, "课程名称");
        if (!DAYS.contains(day)) {
            throw new BusinessException(400, "星期请填写「周一」到「周日」");
        }
        if (!SLOTS.contains(slot)) {
            throw new BusinessException(400, "节次须为 " + String.join("、", SLOTS) + " 中的一档");
        }
        if (place.length() > 40) {
            throw new BusinessException(400, "地点最多 40 个字符");
        }
        if (StringUtils.hasText(place)) {
            rejectControlChars(place, "地点");
        }
        List<Integer> weeks = parseWeekExpression(rawWeeks);
        return new NormalizedCourse(name, day, slot, weeks, StringUtils.hasText(place) ? place : null);
    }

    static List<Integer> parseWeekExpression(String rawWeeks) {
        String text = normalizeDash(cleanText(rawWeeks)).replace('，', ',').replace('、', ',');
        if (!StringUtils.hasText(text) || text.length() > 120) {
            throw new BusinessException(400, "周次请填写 1–30 内的单周或范围，如 1-8,10,12");
        }
        TreeSet<Integer> result = new TreeSet<>();
        for (String part : text.split(",")) {
            Matcher matcher = WEEK_PART.matcher(part.trim());
            if (!matcher.matches()) {
                throw new BusinessException(400, "周次须在第 1–30 周内，且起始周不能大于结束周");
            }
            int from = Integer.parseInt(matcher.group(1));
            int to = matcher.group(2) == null ? from : Integer.parseInt(matcher.group(2));
            if (from < 1 || to > WEEK_COUNT || from > to) {
                throw new BusinessException(400, "周次须在第 1–30 周内，且起始周不能大于结束周");
            }
            for (int w = from; w <= to; w++) {
                result.add(w);
            }
        }
        return new ArrayList<>(result);
    }

    private List<Integer> parseStoredWeeks(String stored) {
        if (!StringUtils.hasText(stored)) {
            return List.of();
        }
        return Arrays.stream(stored.split(","))
                .map(String::trim)
                .filter(StringUtils::hasText)
                .map(Integer::parseInt)
                .sorted()
                .toList();
    }

    static String formatWeeksText(List<Integer> weeks) {
        if (weeks.isEmpty()) {
            return "";
        }
        List<String> segments = new ArrayList<>();
        int start = weeks.get(0);
        int prev = start;
        for (int i = 1; i < weeks.size(); i++) {
            int cur = weeks.get(i);
            if (cur == prev + 1) {
                prev = cur;
            } else {
                segments.add(start == prev ? String.valueOf(start) : start + "-" + prev);
                start = cur;
                prev = cur;
            }
        }
        segments.add(start == prev ? String.valueOf(start) : start + "-" + prev);
        return String.join(",", segments);
    }

    private TimetableDTOs.CourseView toView(TimetableCourseEntity entity) {
        List<Integer> weeks = parseStoredWeeks(entity.getWeeks());
        return TimetableDTOs.CourseView.builder()
                .id(entity.getId())
                .academicYear(entity.getAcademicYear())
                .courseName(entity.getCourseName())
                .dayOfWeek(entity.getDayOfWeek())
                .slotCode(entity.getSlotCode())
                .weeks(weeks)
                .weeksText(formatWeeksText(weeks))
                .place(entity.getPlace())
                .build();
    }

    private List<TimetableCourseEntity> loadUserYearCourses(String userId, String year) {
        return courseMapper.selectList(new LambdaQueryWrapper<TimetableCourseEntity>()
                .eq(TimetableCourseEntity::getUserId, userId)
                .eq(TimetableCourseEntity::getAcademicYear, year));
    }

    private String resolveAvailabilityScope(UserEntity actor, String rawScope) {
        if (!StringUtils.hasText(rawScope)) {
            if (!isTeacher(actor) && DEPARTMENTS.contains(actor.getOrganization())) {
                return actor.getOrganization();
            }
            return "all";
        }
        String scope = rawScope.trim();
        for (String allowed : ALL_SCOPES) {
            if (allowed.equalsIgnoreCase(scope)) {
                return allowed;
            }
        }
        throw new BusinessException(400, "部门范围仅支持 all、IcePhone 或 WeRun");
    }

    private String normalizeYearOrDefault(String raw) {
        if (!StringUtils.hasText(raw)) {
            return DEFAULT_YEAR;
        }
        return normalizeYearStrict(raw);
    }

    private String normalizeYearStrict(String raw) {
        String normalized = normalizeDash(cleanText(raw));
        if (!ACADEMIC_YEARS.contains(normalized)) {
            throw new BusinessException(400, "学年仅支持 " + String.join("、", ACADEMIC_YEARS));
        }
        return normalized;
    }

    private UserEntity lockTimetableOwner(String actorId) {
        UserEntity actor = StringUtils.hasText(actorId) ? userMapper.lockById(actorId) : null;
        if (actor == null) {
            throw new BusinessException(401, "未登录或账号不存在");
        }
        if (isTeacher(actor)) {
            throw new BusinessException(403, "管理员/教师不提供个人课表");
        }
        return actor;
    }

    private UserEntity requireTimetableOwner(String actorId) {
        UserEntity actor = requireActor(actorId);
        if (isTeacher(actor)) {
            throw new BusinessException(403, "管理员/教师不提供个人课表");
        }
        return actor;
    }

    private UserEntity requireActor(String actorId) {
        UserEntity user = StringUtils.hasText(actorId) ? userMapper.selectById(actorId) : null;
        if (user == null) {
            throw new BusinessException(401, "未登录或账号不存在");
        }
        return user;
    }

    private boolean isTeacher(UserEntity user) {
        return "TEACHER".equalsIgnoreCase(user.getRole());
    }

    private String slotKey(String day, String slot, int week) {
        return day + "/" + slot + "/" + week;
    }

    private String joinWeeks(List<Integer> weeks) {
        return weeks.stream().map(String::valueOf).collect(Collectors.joining(","));
    }

    private static String cleanText(String raw) {
        return raw == null ? "" : raw.trim();
    }

    private static String normalizeDash(String value) {
        return value.replace('－', '-').replace('—', '-').replace('–', '-');
    }

    private static void rejectControlChars(String value, String fieldLabel) {
        for (int i = 0; i < value.length(); i++) {
            char ch = value.charAt(i);
            if (Character.isISOControl(ch)) {
                throw new BusinessException(400, fieldLabel + "不能包含控制字符或换行");
            }
        }
    }

    private record NormalizedCourse(String courseName, String dayOfWeek, String slotCode,
                                    List<Integer> weeks, String place) {
    }

    private record CandidateWithLabel(String label, NormalizedCourse course) {
    }
}
