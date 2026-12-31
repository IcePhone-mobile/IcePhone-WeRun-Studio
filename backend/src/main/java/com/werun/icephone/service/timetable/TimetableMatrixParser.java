package com.werun.icephone.service.timetable;

import com.werun.icephone.common.exception.BusinessException;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 解析教务系统二维矩阵课表（如「上午 | 1-2 | 星期一...星期日」）。
 * 忽略首行标题（不存储学号/姓名），支持单格多门课、多周段拆行、单/多段共享尾随地点，
 * 并按 (课程名, 星期, 节次, 地点) 自动合并周次。
 */
public final class TimetableMatrixParser {

    private static final int WEEK_COUNT = 30;
    private static final Map<String, String> DAY_ALIASES = Map.ofEntries(
            Map.entry("星期一", "周一"), Map.entry("周一", "周一"),
            Map.entry("星期二", "周二"), Map.entry("周二", "周二"),
            Map.entry("星期三", "周三"), Map.entry("周三", "周三"),
            Map.entry("星期四", "周四"), Map.entry("周四", "周四"),
            Map.entry("星期五", "周五"), Map.entry("周五", "周五"),
            Map.entry("星期六", "周六"), Map.entry("周六", "周六"),
            Map.entry("星期日", "周日"), Map.entry("星期天", "周日"), Map.entry("周日", "周日")
    );
    private static final List<String> VALID_SLOTS = List.of("1-2", "3-4", "5-6", "7-8", "9-10", "11-12");

    private static final Pattern WEEK_BRACKET = Pattern.compile("\\[([0-9\\s,，、\\-－—–]+)(单|双)?\\]\\s*周?");
    private static final Pattern WEEK_PART = Pattern.compile("^(\\d{1,2})(?:\\s*-\\s*(\\d{1,2}))?$");
    private static final Pattern SLOT_RANGE = Pattern.compile("^(\\d{1,2})\\s*[-－—–]\\s*(\\d{1,2})(?:节)?$");
    private static final Pattern PLACE_HINT = Pattern.compile(
            "(楼|室|馆|厅|场|院|中心|机房|操场|园区|教室|[A-Za-z]-?\\d+|\\d{3,})");

    private TimetableMatrixParser() {
    }

    public record ParsedCourse(String sourceHint, String courseName, String dayOfWeek,
                               String slotCode, List<Integer> weeks, String place) {
    }

    /**
     * 判断表格是否为教务系统二维矩阵课表（任一前 5 行包含至少 3 个星期列头）。
     */
    public static boolean isMatrixFormat(List<List<String>> rows) {
        return findDayHeaderRow(rows) >= 0;
    }

    public static List<ParsedCourse> parse(List<List<String>> rows) {
        int headerIndex = findDayHeaderRow(rows);
        if (headerIndex < 0) {
            throw new BusinessException(400, "未识别到星期表头（星期一至星期日）");
        }
        List<String> headerRow = rows.get(headerIndex);
        Map<Integer, String> dayColumns = new LinkedHashMap<>();
        for (int c = 0; c < headerRow.size(); c++) {
            String day = DAY_ALIASES.get(clean(headerRow.get(c)));
            if (day != null) {
                dayColumns.put(c, day);
            }
        }
        int slotCol = findSlotColumn(rows, headerIndex, dayColumns);
        if (slotCol < 0) {
            throw new BusinessException(400, "未识别到节次列（1-2、3-4、5-6、7-8、9-10、11-12）");
        }

        // 按 (课程名, 星期, 节次, 地点) 合并周次，保留不同教室的精确周段
        Map<MergeKey, TreeSet<Integer>> merged = new LinkedHashMap<>();
        Map<MergeKey, String> hintMap = new LinkedHashMap<>();

        for (int r = headerIndex + 1; r < rows.size(); r++) {
            List<String> row = rows.get(r);
            String rawSlot = slotCol < row.size() ? normalizeDash(clean(row.get(slotCol))) : "";
            String slot = normalizeSlot(rawSlot);
            if (slot == null) {
                continue;
            }
            for (Map.Entry<Integer, String> entry : dayColumns.entrySet()) {
                int col = entry.getKey();
                if (col >= row.size()) {
                    continue;
                }
                String cell = row.get(col);
                if (!StringUtils.hasText(cell)) {
                    continue;
                }
                String day = entry.getValue();
                String cellHint = day + " " + slot + " 节";
                List<RawSegment> segments = parseCell(cell, cellHint);
                for (RawSegment seg : segments) {
                    String place = StringUtils.hasText(seg.place()) ? seg.place() : null;
                    MergeKey key = new MergeKey(seg.courseName(), day, slot, place);
                    merged.computeIfAbsent(key, k -> new TreeSet<>()).addAll(seg.weeks());
                    hintMap.putIfAbsent(key, cellHint);
                }
            }
        }

        List<ParsedCourse> result = new ArrayList<>();
        for (Map.Entry<MergeKey, TreeSet<Integer>> entry : merged.entrySet()) {
            MergeKey k = entry.getKey();
            result.add(new ParsedCourse(
                    hintMap.get(k),
                    k.courseName(),
                    k.dayOfWeek(),
                    k.slotCode(),
                    new ArrayList<>(entry.getValue()),
                    k.place()));
        }
        if (result.isEmpty()) {
            throw new BusinessException(400, "课表中没有可导入的课程");
        }
        return result;
    }

    private static List<RawSegment> parseCell(String cellText, String cellHint) {
        String normalized = cellText.replace("\r\n", "\n").replace('\r', '\n');
        List<String> lines = new ArrayList<>();
        for (String line : normalized.split("\n")) {
            String trimmed = line.trim();
            if (!trimmed.isEmpty()) {
                lines.add(trimmed);
            }
        }
        List<RawSegment> result = new ArrayList<>();
        String currentCourse = null;
        List<PendingSegment> currentSegments = new ArrayList<>();
        List<PendingSegment> lastLinePlaceless = new ArrayList<>();

        for (String line : lines) {
            if (WEEK_BRACKET.matcher(line).find()) {
                if (!StringUtils.hasText(currentCourse)) {
                    throw new BusinessException(400, cellHint + "：未找到课程名称（" + line + "）");
                }
                List<String> parts = splitByTopLevelComma(line);
                List<PendingSegment> newLinePlaceless = new ArrayList<>();
                for (int i = 0; i < parts.size(); i++) {
                    String part = parts.get(i).trim();
                    if (part.isEmpty()) {
                        continue;
                    }
                    Matcher m = WEEK_BRACKET.matcher(part);
                    if (!m.find()) {
                        // 典型形态：「M楼-106，李春山[16，17]周」首段是上一行末尾周段的地点
                        if (i == 0 && !lastLinePlaceless.isEmpty()) {
                            String place = stripTrailingComma(part);
                            for (PendingSegment ps : lastLinePlaceless) {
                                ps.place = place;
                            }
                            lastLinePlaceless.clear();
                        }
                        continue;
                    }
                    List<Integer> weeks = parseBracketWeeks(m.group(1), m.group(2), cellHint);
                    String tail = stripTrailingComma(part.substring(m.end()).trim());
                    PendingSegment seg = new PendingSegment(weeks, tail.isEmpty() ? null : tail);
                    currentSegments.add(seg);
                    if (seg.place == null) {
                        newLinePlaceless.add(seg);
                    }
                }
                lastLinePlaceless = newLinePlaceless;
            } else {
                // 不含 [..] 周次：可能是地点行（上一行周段缺少地点），也可能是新课程名
                if (!currentSegments.isEmpty() && !lastLinePlaceless.isEmpty() && looksLikePlace(line)) {
                    String place = stripTrailingComma(line);
                    for (PendingSegment ps : lastLinePlaceless) {
                        ps.place = place;
                    }
                    lastLinePlaceless.clear();
                } else {
                    flushCourse(result, currentCourse, currentSegments);
                    currentCourse = line;
                    currentSegments.clear();
                    lastLinePlaceless.clear();
                }
            }
        }
        flushCourse(result, currentCourse, currentSegments);
        return result;
    }

    private static void flushCourse(List<RawSegment> out, String courseName,
                                    List<PendingSegment> segments) {
        if (!StringUtils.hasText(courseName) || segments.isEmpty()) {
            return;
        }
        for (PendingSegment seg : segments) {
            out.add(new RawSegment(courseName, seg.weeks, seg.place));
        }
    }

    private static List<String> splitByTopLevelComma(String line) {
        List<String> parts = new ArrayList<>();
        StringBuilder current = new StringBuilder();
        int depth = 0;
        for (int i = 0; i < line.length(); i++) {
            char ch = line.charAt(i);
            if (ch == '[' || ch == '（' || ch == '(') {
                depth++;
                current.append(ch);
            } else if (ch == ']' || ch == '）' || ch == ')') {
                if (depth > 0) {
                    depth--;
                }
                current.append(ch);
            } else if (depth == 0 && (ch == ',' || ch == '，')) {
                parts.add(current.toString());
                current.setLength(0);
            } else {
                current.append(ch);
            }
        }
        parts.add(current.toString());
        return parts;
    }

    private static List<Integer> parseBracketWeeks(String expr, String parity, String cellHint) {
        String normalized = normalizeDash(clean(expr)).replace('，', ',').replace('、', ',');
        TreeSet<Integer> weeks = new TreeSet<>();
        for (String token : normalized.split(",")) {
            String t = token.trim();
            if (t.isEmpty()) {
                continue;
            }
            Matcher m = WEEK_PART.matcher(t);
            if (!m.matches()) {
                throw new BusinessException(400, cellHint + "：无法解析周次「" + expr + "」");
            }
            int from = Integer.parseInt(m.group(1));
            int to = m.group(2) == null ? from : Integer.parseInt(m.group(2));
            if (from < 1 || to > WEEK_COUNT || from > to) {
                throw new BusinessException(400, cellHint + "：周次超出 1–30 范围「" + expr + "」");
            }
            for (int w = from; w <= to; w++) {
                if ("单".equals(parity) && w % 2 == 0) {
                    continue;
                }
                if ("双".equals(parity) && w % 2 != 0) {
                    continue;
                }
                weeks.add(w);
            }
        }
        if (weeks.isEmpty()) {
            throw new BusinessException(400, cellHint + "：周次为空「" + expr + "」");
        }
        return new ArrayList<>(weeks);
    }

    private static boolean looksLikePlace(String line) {
        return PLACE_HINT.matcher(line).find();
    }

    private static String stripTrailingComma(String s) {
        String out = s.trim();
        while (out.endsWith(",") || out.endsWith("，")) {
            out = out.substring(0, out.length() - 1).trim();
        }
        return out;
    }

    private static int findDayHeaderRow(List<List<String>> rows) {
        int maxScan = Math.min(rows.size(), 5);
        for (int r = 0; r < maxScan; r++) {
            int hits = 0;
            for (String cell : rows.get(r)) {
                if (DAY_ALIASES.containsKey(clean(cell))) {
                    hits++;
                }
            }
            if (hits >= 3) {
                return r;
            }
        }
        return -1;
    }

    private static int findSlotColumn(List<List<String>> rows, int headerIndex,
                                      Map<Integer, String> dayColumns) {
        for (int r = headerIndex + 1; r < rows.size(); r++) {
            List<String> row = rows.get(r);
            for (int c = 0; c < row.size(); c++) {
                if (dayColumns.containsKey(c)) {
                    continue;
                }
                if (normalizeSlot(normalizeDash(clean(row.get(c)))) != null) {
                    return c;
                }
            }
        }
        return -1;
    }

    private static String normalizeSlot(String raw) {
        if (!StringUtils.hasText(raw)) {
            return null;
        }
        Matcher m = SLOT_RANGE.matcher(raw);
        if (!m.matches()) {
            return null;
        }
        String candidate = Integer.parseInt(m.group(1)) + "-" + Integer.parseInt(m.group(2));
        return VALID_SLOTS.contains(candidate) ? candidate : null;
    }

    private static String clean(String raw) {
        return raw == null ? "" : raw.trim();
    }

    private static String normalizeDash(String s) {
        return s.replace('－', '-').replace('—', '-').replace('–', '-');
    }

    private static final class PendingSegment {
        final List<Integer> weeks;
        String place;

        PendingSegment(List<Integer> weeks, String place) {
            this.weeks = weeks;
            this.place = place;
        }
    }

    private record RawSegment(String courseName, List<Integer> weeks, String place) {
    }

    private record MergeKey(String courseName, String dayOfWeek, String slotCode, String place) {
    }
}
