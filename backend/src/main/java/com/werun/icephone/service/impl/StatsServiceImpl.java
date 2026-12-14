package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.dto.stats.StatsOverviewDTO;
import com.werun.icephone.dto.stats.StudentMonthlyStatDTO;
import com.werun.icephone.entity.PostEntity;
import com.werun.icephone.entity.PostLikeEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.PostLikeMapper;
import com.werun.icephone.mapper.PostMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.StatsService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.util.CollectionUtils;
import org.springframework.util.StringUtils;

import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class StatsServiceImpl implements StatsService {

    private final UserMapper userMapper;
    private final PostMapper postMapper;
    private final PostLikeMapper postLikeMapper;
    private final ObjectMapper objectMapper;

    private static final DateTimeFormatter TIME_FORMATTER = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");

    @Override
    public List<StudentMonthlyStatDTO> getMonthlyStats(String month, String department, String currentUserId) {
        checkTeacherPermission(currentUserId);

        YearMonth ym = parseYearMonth(month);
        String targetMonth = ym.toString();
        LocalDateTime startTime = ym.atDay(1).atStartOfDay();
        LocalDateTime endTime = ym.plusMonths(1).atDay(1).atStartOfDay();

        // 1. 查询全部学生
        List<UserEntity> allStudents = userMapper.selectList(
                new LambdaQueryWrapper<UserEntity>()
                        .eq(UserEntity::getRole, "STUDENT")
        );

        if (CollectionUtils.isEmpty(allStudents)) {
            return Collections.emptyList();
        }

        // 2. 部门筛选
        List<UserEntity> filteredStudents = allStudents.stream()
                .filter(student -> matchesDepartment(student, department))
                .collect(Collectors.toList());

        if (filteredStudents.isEmpty()) {
            return Collections.emptyList();
        }

        List<String> studentIds = filteredStudents.stream().map(UserEntity::getId).collect(Collectors.toList());

        // 3. 统计时间范围内的动态
        List<PostEntity> posts = postMapper.selectList(
                new LambdaQueryWrapper<PostEntity>()
                        .in(PostEntity::getAuthorId, studentIds)
                        .ge(PostEntity::getCreateTime, startTime)
                        .lt(PostEntity::getCreateTime, endTime)
                        .orderByDesc(PostEntity::getCreateTime)
        );

        Map<String, List<PostEntity>> postsByAuthor = posts.stream()
                .collect(Collectors.groupingBy(PostEntity::getAuthorId));

        // 4. 组装统计指标
        List<StudentMonthlyStatDTO> statList = new ArrayList<>();
        for (UserEntity student : filteredStudents) {
            List<PostEntity> studentPosts = postsByAuthor.getOrDefault(student.getId(), Collections.emptyList());
            int postCount = studentPosts.size();
            int likeReceivedCount = studentPosts.stream()
                    .mapToInt(p -> p.getLikeCount() != null ? p.getLikeCount() : 0)
                    .sum();
            int commentReceivedCount = studentPosts.stream()
                    .mapToInt(p -> p.getCommentCount() != null ? p.getCommentCount() : 0)
                    .sum();
            LocalDateTime lastPostTime = !studentPosts.isEmpty() ? studentPosts.get(0).getCreateTime() : null;

            String deptStr = student.getOrganization() != null
                    ? (student.getOrganization() + " · " + student.getSubDepartment())
                    : student.getSubDepartment();

            statList.add(StudentMonthlyStatDTO.builder()
                    .userId(student.getId())
                    .userName(student.getName())
                    .gender(student.getGender())
                    .department(deptStr)
                    .studentNo(student.getStudentOrTeacherId() != null ? student.getStudentOrTeacherId() : "-")
                    .month(targetMonth)
                    .postCount(postCount)
                    .likeReceivedCount(likeReceivedCount)
                    .commentReceivedCount(commentReceivedCount)
                    .lastPostTime(lastPostTime)
                    .build());
        }

        // 5. 按发帖量倒序、获赞数倒序、姓名升序排列 (排行榜展示)
        statList.sort(Comparator
                .comparing(StudentMonthlyStatDTO::getPostCount).reversed()
                .thenComparing(Comparator.comparing(StudentMonthlyStatDTO::getLikeReceivedCount).reversed())
                .thenComparing(StudentMonthlyStatDTO::getUserName));

        return statList;
    }

    @Override
    public StatsOverviewDTO getOverview(String month, String department, String currentUserId) {
        checkTeacherPermission(currentUserId);

        YearMonth ym = parseYearMonth(month);
        List<StudentMonthlyStatDTO> stats = getMonthlyStats(month, department, currentUserId);

        int totalPosts = stats.stream().mapToInt(StudentMonthlyStatDTO::getPostCount).sum();
        int totalLikes = stats.stream().mapToInt(StudentMonthlyStatDTO::getLikeReceivedCount).sum();
        int totalComments = stats.stream().mapToInt(StudentMonthlyStatDTO::getCommentReceivedCount).sum();
        int activeStudentCount = (int) stats.stream().filter(s -> s.getPostCount() > 0).count();
        int totalStudentCount = stats.size();

        StudentMonthlyStatDTO topPoster = null;
        if (!stats.isEmpty() && stats.get(0).getPostCount() > 0) {
            topPoster = stats.get(0);
        }

        return StatsOverviewDTO.builder()
                .month(ym.toString())
                .department(StringUtils.hasText(department) ? department : "全部部门")
                .totalPosts(totalPosts)
                .totalLikes(totalLikes)
                .totalComments(totalComments)
                .activeStudentCount(activeStudentCount)
                .totalStudentCount(totalStudentCount)
                .topPoster(topPoster)
                .build();
    }

    @Override
    public List<PostDTO> getStudentPostsByMonth(String studentId, String month, String currentUserId) {
        checkTeacherPermission(currentUserId);

        UserEntity student = userMapper.selectById(studentId);
        if (student == null) {
            throw new BusinessException(404, "指定学生不存在");
        }

        YearMonth ym = parseYearMonth(month);
        LocalDateTime startTime = ym.atDay(1).atStartOfDay();
        LocalDateTime endTime = ym.plusMonths(1).atDay(1).atStartOfDay();

        List<PostEntity> posts = postMapper.selectList(
                new LambdaQueryWrapper<PostEntity>()
                        .eq(PostEntity::getAuthorId, studentId)
                        .ge(PostEntity::getCreateTime, startTime)
                        .lt(PostEntity::getCreateTime, endTime)
                        .orderByDesc(PostEntity::getCreateTime)
        );

        if (CollectionUtils.isEmpty(posts)) {
            return Collections.emptyList();
        }

        // 查询当前教师的点赞状态
        Set<String> likedPostIds = new HashSet<>();
        if (StringUtils.hasText(currentUserId)) {
            Set<String> postIds = posts.stream().map(PostEntity::getId).collect(Collectors.toSet());
            List<PostLikeEntity> likes = postLikeMapper.selectList(
                    new LambdaQueryWrapper<PostLikeEntity>()
                            .eq(PostLikeEntity::getUserId, currentUserId)
                            .in(PostLikeEntity::getPostId, postIds)
            );
            likedPostIds = likes.stream().map(PostLikeEntity::getPostId).collect(Collectors.toSet());
        }

        String deptStr = student.getOrganization() != null
                ? (student.getOrganization() + " · " + student.getSubDepartment())
                : student.getSubDepartment();

        final Set<String> finalLikedPostIds = likedPostIds;
        return posts.stream().map(p -> {
            List<String> images = new ArrayList<>();
            if (StringUtils.hasText(p.getImagesJson())) {
                try {
                    images = objectMapper.readValue(p.getImagesJson(), new TypeReference<List<String>>() {});
                } catch (Exception e) {
                    log.warn("解析动态图片 JSON 失败", e);
                }
            }

            return PostDTO.builder()
                    .id(p.getId())
                    .authorId(student.getId())
                    .authorName(student.getName())
                    .authorGender(student.getGender())
                    .authorRole(student.getRole())
                    .department(deptStr)
                    .content(p.getContent())
                    .images(images)
                    .likeCount(p.getLikeCount() != null ? p.getLikeCount() : 0)
                    .isLiked(finalLikedPostIds.contains(p.getId()))
                    .commentCount(p.getCommentCount() != null ? p.getCommentCount() : 0)
                    .createdAt(p.getCreateTime())
                    .build();
        }).collect(Collectors.toList());
    }

    @Override
    public byte[] exportMonthlyStatsCsv(String month, String department, String currentUserId) {
        checkTeacherPermission(currentUserId);

        List<StudentMonthlyStatDTO> stats = getMonthlyStats(month, department, currentUserId);
        YearMonth ym = parseYearMonth(month);

        StringBuilder sb = new StringBuilder();
        // 1. 写入 UTF-8 BOM，确保 Excel 打开中文不乱码
        sb.append('\uFEFF');

        // 2. 表头
        sb.append("学号,姓名,性别,所属组织,技术方向,统计月份,月度发帖量,累计获赞数,累计获评数,最近发帖时间\n");

        // 3. 数据行
        for (StudentMonthlyStatDTO item : stats) {
            String org = "-";
            String subDept = "-";
            if (item.getDepartment() != null) {
                String[] parts = item.getDepartment().split(" · ");
                if (parts.length >= 2) {
                    org = parts[0];
                    subDept = parts[1];
                } else {
                    subDept = parts[0];
                }
            }

            String genderStr = item.getGender() != null && item.getGender() == 2 ? "女" : "男";
            String lastPostTimeStr = item.getLastPostTime() != null ? item.getLastPostTime().format(TIME_FORMATTER) : "-";

            sb.append(escapeCsv(item.getStudentNo())).append(",")
                    .append(escapeCsv(item.getUserName())).append(",")
                    .append(escapeCsv(genderStr)).append(",")
                    .append(escapeCsv(org)).append(",")
                    .append(escapeCsv(subDept)).append(",")
                    .append(escapeCsv(item.getMonth())).append(",")
                    .append(item.getPostCount()).append(",")
                    .append(item.getLikeReceivedCount()).append(",")
                    .append(item.getCommentReceivedCount()).append(",")
                    .append(escapeCsv(lastPostTimeStr)).append("\n");
        }

        return sb.toString().getBytes(StandardCharsets.UTF_8);
    }

    private void checkTeacherPermission(String currentUserId) {
        if (!StringUtils.hasText(currentUserId)) {
            throw new BusinessException(401, "请先登录或登录已过期");
        }
        UserEntity user = userMapper.selectById(currentUserId);
        if (user == null || !"TEACHER".equalsIgnoreCase(user.getRole())) {
            throw new BusinessException(403, "仅教师具备访问数据看板的权限");
        }
    }

    private YearMonth parseYearMonth(String month) {
        if (StringUtils.hasText(month)) {
            try {
                return YearMonth.parse(month.trim());
            } catch (Exception e) {
                log.warn("无法解析指定月份格式 [{}], 回退为当前月", month);
            }
        }
        return YearMonth.now();
    }

    private boolean matchesDepartment(UserEntity student, String department) {
        if (!StringUtils.hasText(department) || "全部部门".equals(department.trim())) {
            return true;
        }

        String dept = department.trim();
        String studentDept = student.getOrganization() != null
                ? (student.getOrganization() + " · " + student.getSubDepartment())
                : student.getSubDepartment();

        if (dept.equals(studentDept)) {
            return true;
        }

        // 兼容单匹配一级组织或二级方向
        if (dept.equals(student.getOrganization()) || dept.equals(student.getSubDepartment())) {
            return true;
        }

        return false;
    }

    private String escapeCsv(String text) {
        if (text == null) {
            return "\"\"";
        }
        if (text.contains(",") || text.contains("\"") || text.contains("\n") || text.contains("\r")) {
            return "\"" + text.replace("\"", "\"\"") + "\"";
        }
        return "\"" + text + "\"";
    }
}
