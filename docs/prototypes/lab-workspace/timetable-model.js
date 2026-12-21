'use strict';

const Timetable = (() => {
  const years = ['2025–2026', '2026–2027', '2027–2028'];
  const defaultYear = years[1];
  const defaultWeek = 12;
  const weekCount = 30;
  const days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  const periods = [
    { label: '上午', slots: ['1-2', '3-4'] },
    { label: '下午', slots: ['5-6', '7-8'] },
    { label: '晚上', slots: ['9-10', '11-12'] },
  ];
  const slots = periods.flatMap(period => period.slots);
  const slotTimes = {
    '1-2': ['08:00', '08:45'], '3-4': ['10:05', '11:50'],
    '5-6': ['14:00', '15:45'], '7-8': ['16:05', '17:50'],
    '9-10': ['18:40', '20:25'], '11-12': ['20:45', '22:30'],
  };
  const headers = ['课程名称', '星期', '节次', '周次', '地点'];
  const maxRows = 200;
  const maxFileSize = 1024 * 1024;
  const sample = [
    ['程序设计', '周一', '1-2', '1-16', '教学楼 A302'],
    ['高等数学', '周一', '7-8', '1-15', '教学楼 B205'],
    ['大学英语', '周二', '3-4', '1-16', '教学楼 A204'],
    ['大学物理', '周三', '1-2', '1-14', '教学楼 B103'],
    ['数据结构', '周三', '5-6', '10-20', '实验楼 B402'],
    ['线性代数', '周四', '3-4', '1-15', '教学楼 A306'],
    ['程序设计', '周五', '5-6', '1-16', '实验楼 A207'],
    ['创新实践', '周五', '9-10', '11-18', '创新中心 201'],
  ];
  const demoRows = {
    member: sample,
    lead: [['实验设计', '周一', '1-2', '1-16'], ['组织管理', '周四', '5-6', '1-20']],
    xu: [['应用统计', '周一', '1-2', '1-17'], ['算法设计', '周三', '3-4', '9-20']],
    song: [['软件测试', '周一', '1-2', '1-16'], ['技术写作', '周二', '5-6', '1-18']],
    moon: [['计算机网络', '周一', '1-2', '1-18'], ['应用建模', '周五', '3-4', '1-14']],
    yu: [['移动应用开发', '周一', '1-2', '1-16'], ['数据分析', '周四', '7-8', '1-16']],
    yi: [['交互设计', '周一', '1-2', '1-18'], ['软件工程', '周三', '9-10', '1-17']],
  };
  const asText = value => typeof value === 'string' || typeof value === 'number' ? String(value).trim() : '';
  const normalizeDash = value => asText(value).replace(/[－—–]/g, '-');
  function parseWeeks(value) {
    const text = normalizeDash(value).replace(/[，、]/g, ',');
    const result = new Set();
    if (!text || text.length > 120) throw new Error('周次请填写 1–30 内的单周或范围，如 1-8,10,12。');
    for (const part of text.split(',')) {
      const match = /^(\d{1,2})(?:\s*-\s*(\d{1,2}))?$/.exec(part.trim());
      const from = Number(match?.[1]);
      const to = Number(match?.[2] ?? match?.[1]);
      if (!match || from < 1 || to > weekCount || from > to) throw new Error('周次须在第 1–30 周内，且起始周不能大于结束周。');
      for (let week = from; week <= to; week++) result.add(week);
    }
    return [...result].sort((a, b) => a - b);
  }
  function normalizeCourse([rawName, rawDay, rawSlot, rawWeeks, rawPlace]) {
    const name = asText(rawName), day = asText(rawDay), slot = normalizeDash(rawSlot), place = asText(rawPlace);
    if (!name || name.length > 40) throw new Error('课程名称必填，最多 40 个字符。');
    if (!days.includes(day)) throw new Error('星期请填写「周一」到「周日」。');
    if (!slots.includes(slot)) throw new Error(`节次须为 ${slots.join('、')} 中的一档。`);
    if (place.length > 40) throw new Error('地点最多 40 个字符。');
    return { name, day, slot, weeks: parseWeeks(rawWeeks), place };
  }
  function addCourses(existing, candidates) {
    const occupied = new Map();
    for (const course of existing) for (const week of course.weeks) occupied.set(`${course.day}/${course.slot}/${week}`, course.name);
    return [...existing, ...candidates.map(({ course, row }, index) => {
      for (const week of course.weeks) {
        const key = `${course.day}/${course.slot}/${week}`;
        if (occupied.has(key)) throw new Error(`${row ? `第 ${row} 行：` : ''}第 ${week} 周${course.day} ${course.slot} 节已安排「${occupied.get(key)}」。`);
        occupied.set(key, course.name);
      }
      return { ...course, id: existing.length + index + 1 };
    })];
  }
  function readCourseRows(rows) {
    const [heading, ...data] = rows;
    if (!heading || !headers.slice(0, 4).every((name, index) => asText(heading[index]) === name)
      || (heading[4] != null && asText(heading[4]) !== headers[4]) || heading.slice(5).some(cell => cell != null)) {
      throw new Error('表头应为：课程名称、星期、节次、周次、地点（地点列可省略）。');
    }
    if (data.length > maxRows) throw new Error(`模板最多支持 ${maxRows} 行课程。`);
    const result = [];
    for (const [index, cells] of data.entries()) {
      if (cells.every(cell => cell == null || (typeof cell === 'string' && !cell.trim()))) continue;
      const row = index + 2;
      try {
        if (cells.slice(5).some(cell => cell != null)) throw new Error('请删除模板之外的列。');
        result.push({ row, course: normalizeCourse(cells) });
      } catch (error) { throw new Error(`第 ${row} 行：${error.message}`); }
    }
    if (!result.length) throw new Error('Excel 中没有可导入的课程。');
    return result;
  }
  function seed() {
    const byRole = Object.create(null);
    for (const [role, rows] of Object.entries(demoRows)) {
      const courses = addCourses([], rows.map(row => ({ course: normalizeCourse(row) })));
      byRole[role] = { [defaultYear]: courses };
    }
    return { year: defaultYear, week: defaultWeek, byRole };
  }
  function coursesFor(state, role, year = state.year) {
    return state.byRole[role]?.[year] ?? [];
  }
  function save(state, role, year, candidates) {
    const updated = addCourses(coursesFor(state, role, year), candidates);
    (state.byRole[role] ??= Object.create(null))[year] = updated;
  }
  function forWeek(courses, week) { return courses.filter(course => course.weeks.includes(week)); }
  return { years, defaultYear, defaultWeek, weekCount, days, periods, slots, slotTimes, maxRows, maxFileSize, normalizeCourse, readCourseRows, seed, coursesFor, save, forWeek };
})();

if (typeof module === 'object' && module.exports) module.exports = Timetable;
