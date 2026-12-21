'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');
const timetable = require('./timetable-model.js');
const samplePath = path.join(__dirname, 'assets/timetable-template.xlsx');
const headers = ['课程名称', '星期', '节次', '周次', '地点'];
const course = (name, day, slot, weeks) => ({ course: timetable.normalizeCourse([name, day, slot, weeks]) });

function excelReader() {
  const script = fs.readFileSync(path.join(__dirname, 'vendor/timetable-xlsx.js'), 'utf8');
  return vm.runInNewContext(`${script}\nTimetableXlsx`, { TextDecoder, TextEncoder, Uint8Array, ArrayBuffer, Blob });
}

test('timetable has a 30-week year with seven days and the six requested periods', () => {
  assert.equal(timetable.weekCount, 30);
  assert.deepEqual(timetable.days, ['周一', '周二', '周三', '周四', '周五', '周六', '周日']);
  assert.deepEqual(timetable.periods.map(({ label, slots }) => [label, ...slots]), [
    ['上午', '1-2', '3-4'], ['下午', '5-6', '7-8'], ['晚上', '9-10', '11-12'],
  ]);
  assert.deepEqual(course('统计学', '周二', '1-2', '1–3，2,30').course.weeks, [1, 2, 3, 30]);
  for (const invalid of ['0', '31', '6-4', '1.5', '2,,5']) assert.throws(() => course('课', '周二', '1-2', invalid), /周次/);
  assert.throws(() => course('课', '周二', '1-3', '4'), /节次/);
});

test('manual courses show only in the selected year, role and weeks', () => {
  const state = timetable.seed(), [year, , anotherYear] = timetable.years;
  timetable.save(state, 'lead', year, [course('实验课', '周日', '11-12', '1,29-30')]);
  const courses = timetable.coursesFor(state, 'lead', year);
  assert.equal(timetable.forWeek(courses, 1)[0].name, '实验课');
  assert.equal(timetable.forWeek(courses, 30)[0].slot, '11-12');
  assert.equal(timetable.forWeek(courses, 2).length, 0);
  assert.equal(timetable.coursesFor(state, 'lead', anotherYear).length, 0);
  assert.equal(timetable.coursesFor(state, 'xu', year).length, 0);
});

test('invalid rows and schedule conflicts never commit a partial batch', () => {
  const state = timetable.seed(), year = state.year;
  timetable.save(state, 'teacher', year, [course('原课程', '周一', '1-2', '3-5')]);
  assert.throws(() => timetable.readCourseRows([headers, ['星期错', '星期六', '1-2', 5]]), /第 2 行.*星期/);
  assert.throws(() => timetable.readCourseRows([headers, ['n', '周二', '1-2', 2, '', '额外列']]), /第 2 行.*模板之外/);
  assert.throws(() => timetable.readCourseRows([['Wrong heading']]), /表头/);
  const rows = timetable.readCourseRows([headers, ['合法', '周一', '1-2', '1-2'], ['冲突', '周一', '1-2', '2-3']]);
  assert.throws(() => timetable.save(state, 'teacher', year, rows), /第 3 行.*第 2 周/);
  assert.deepEqual(timetable.coursesFor(state, 'teacher', year).map(item => item.name), ['原课程']);
});

test('the shipped offline Excel reader imports the real downloadable workbook', async () => {
  const reader = excelReader(), state = timetable.seed();
  const rows = await reader.readCourses(new Blob([fs.readFileSync(samplePath)]));
  const candidates = timetable.readCourseRows(rows);
  timetable.save(state, 'member', state.year, candidates);
  const courses = timetable.coursesFor(state, 'member');
  assert.deepEqual(timetable.forWeek(courses.filter(c => c.name === '学术写作' || c.name === '实验方法'), 12).map(c => c.name), ['学术写作', '实验方法']);
  assert.deepEqual(timetable.forWeek(courses.filter(c => c.name === '学术写作' || c.name === '实验方法'), 11).map(c => c.name), ['实验方法']);
  await assert.rejects(reader.readCourses(new Blob(['not a workbook'])));
});

test('timetable exposes the exact clock range without changing Excel slot labels', () => {
  assert.deepEqual(timetable.slotTimes, {
    '1-2':['08:00','08:45'], '3-4':['10:05','11:50'], '5-6':['14:00','15:45'],
    '7-8':['16:05','17:50'], '9-10':['18:40','20:25'], '11-12':['20:45','22:30'],
  });
  assert.deepEqual(timetable.slots, Object.keys(timetable.slotTimes));
});
