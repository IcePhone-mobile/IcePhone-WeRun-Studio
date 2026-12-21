'use strict';

const slotRange = slot => Timetable.slotTimes[slot].join('–');
function timetableSlotHeading(slot) {
  const [start, end] = Timetable.slotTimes[slot];
  return `<th scope="row" class="tt-slot" aria-label="${slot} 节，${slotRange(slot)}"><strong>${slot}</strong><span aria-hidden="true">${start}<br>${end}</span></th>`;
}

function renderTimetable() {
  const { year, week } = state.timetable;
  const courses = Timetable.forWeek(Timetable.coursesFor(state.timetable, state.role), week);
  const grid = new Map(courses.map(course => [`${course.day}/${course.slot}`, course]));
  const courseCell = (day, slot, dayIndex, slotIndex) => {
    const course = grid.get(`${day}/${slot}`);
    if (!course) return `<button class="tt-cell tt-empty" type="button" aria-label="${day} ${slot} 节，新增课程" data-act="courseNew" data-id="${dayIndex}:${slotIndex}">+</button>`;
    const tone = [...course.name].reduce((sum, char) => sum + char.codePointAt(0), 0) % 3;
    return `<button class="tt-cell tt-course tt-tone-${tone}" type="button" data-act="courseDetail" data-id="${course.id}" aria-label="${E(`${day} ${slot} 节，${course.name}${course.place ? `，${course.place}` : ''}`)}"><strong>${E(course.name)}</strong>${course.place ? `<small>${E(course.place)}</small>` : ''}</button>`;
  };
  const navButton = (delta, label, icon, disabled) => `<button class="tt-arrow" type="button" data-act="courseWeek" data-id="${delta}" aria-label="${label}" ${disabled ? 'disabled' : ''}>${I(icon)}</button>`;
  return `<section class="tt-page" aria-label="个人课表">
    <div class="tt-heading"><div><p class="tt-kicker">教学周课表</p><h3>我的课表</h3></div><label class="tt-select">学年<select data-change="courseYear" data-focus="course-year">${select(Timetable.years.map(y => [y, `${y} 学年`]), year)}</select></label></div>
    <div class="tt-weekbar">${navButton(-1, '上一教学周', 'back', week === 1)}<label><span class="tt-sr-only">教学周</span><select data-change="courseWeek" data-focus="course-week">${select(Array.from({ length: Timetable.weekCount }, (_, i) => [i + 1, `第 ${i + 1} 周`]), week)}</select></label>${navButton(1, '下一教学周', 'chev', week === Timetable.weekCount)}<span class="tt-count" aria-live="polite">${courses.length} 堂课</span></div>
    <div class="tt-tools">${act('新增课程', 'courseNew', '', 'primary small', 'plus')}${act('导入 Excel', 'courseImport', '', 'outline small', 'file')}</div>
    <div class="tt-board"><table class="tt-grid" aria-label="第 ${week} 教学周课程表"><thead><tr><th scope="col">节次</th>${Timetable.days.map(day => `<th scope="col" aria-label="${day}">${day.slice(1)}</th>`).join('')}</tr></thead>${Timetable.periods.map(({ label, slots }, i) => `<tbody><tr class="tt-period"><th scope="rowgroup" colspan="8">${label}</th></tr>${slots.map((slot, j) => `<tr>${timetableSlotHeading(slot)}${Timetable.days.map((day, dayIndex) => `<td>${courseCell(day, slot, dayIndex, i * 2 + j)}</td>`).join('')}</tr>`).join('')}</tbody>`).join('')}</table></div>
    <p class="tt-note">${courses.length ? '点课程看详情，点 + 在对应节次新增。' : '本周暂无课程，点任意 + 新增，或导入 Excel。'}</p>
  </section>`;
}

function openTimetableAdd(id) {
  const { year, week } = state.timetable;
  const role = state.role;
  const [dayIndex, slotIndex] = id ? id.split(':').map(Number) : [0, 0];
  const fields = note(`添加到 ${year} 学年 · 当前第 ${week} 周`)
    + field('课程名称', 'courseName', '', 'text', true, '', 40)
    + optField('星期', 'courseDay', Timetable.days.map(day => [day, day]), Timetable.days[dayIndex])
    + optField('节次', 'courseSlot', Timetable.slots.map(slot => [slot, `${slot} 节 · ${slotRange(slot)}`]), Timetable.slots[slotIndex])
    + field('周次', 'courseWeeks', week, 'text', true, '教学周 1–30，可填 1-8,10,12。')
    + field('地点（选填）', 'coursePlace', '', 'text', false, '', 40);
  modal('新增课程', fields, '保存课程', data => {
    const course = Timetable.normalizeCourse(['courseName', 'courseDay', 'courseSlot', 'courseWeeks', 'coursePlace'].map(key => data.get(key)));
    check(state.role === role && canUseTimetable(role), '当前身份不能保存这门课程。');
    Timetable.save(state.timetable, role, year, [{ course }]);
    return course.weeks.includes(week) ? '已添加课程。' : `已添加课程，当前周无此课程；最早在第 ${course.weeks[0]} 周。`;
  });
}

function openTimetableDetail(id) {
  const course = Timetable.forWeek(Timetable.coursesFor(state.timetable, state.role), state.timetable.week).find(item => String(item.id) === id);
  if (!course) return;
  modal(course.name, kv([['学年', state.timetable.year], ['节次', `${course.day} · ${course.slot} 节`], ['上课时间', slotRange(course.slot)], ['教学周', course.weeks.join('、')], ['地点', course.place || '未填写']]), null, null);
}

function openTimetableImport() {
  const { year } = state.timetable;
  const role = state.role, timetable = state.timetable;
  modal('导入 Excel 课程', note(`课程将添加到 ${year} 学年，不覆盖已有课程。`)
    + `<p class="hint">读取第一个工作表。按模板填写课程名称、星期、节次、周次和地点；最多 ${Timetable.maxRows} 行，文件不超过 1 MB。</p>`
    + '<a class="tt-template" href="./assets/timetable-template.xlsx" download>下载 Excel 模板</a>'
    + '<label class="field">选择 Excel 文件<input type="file" name="courseFile" accept=".xlsx,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" required></label>'
    + '<p class="hint">只接受 .xlsx。格式错误或节次冲突时不会导入任何一行；文件不会上传，刷新后恢复演示数据。</p>', '导入课程', async (data, isActive) => {
      const file = data.get('courseFile');
      check(file?.size && /\.xlsx$/i.test(file.name), '请选择有效的 .xlsx 文件。');
      check(file.size <= Timetable.maxFileSize, '文件超过 1 MB，请删减后重试。');
      let rows;
      try { rows = await TimetableXlsx.readCourses(file); }
      catch { throw new Error('无法读取此 Excel，请使用未加密的 .xlsx 模板文件。'); }
      if (!isActive() || state.role !== role || !canUseTimetable(role)) return;
      const candidates = Timetable.readCourseRows(rows);
      Timetable.save(timetable, role, year, candidates);
      return `已导入 ${candidates.length} 条课程安排。`;
    });
}
