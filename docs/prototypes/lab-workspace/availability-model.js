'use strict';

function availabilityScopes(role = state.role) {
  if (isTeacher(role)) return ['all', ...DEPARTMENTS];
  const department = deptOf(role);
  return role === 'lead' && DEPARTMENTS.includes(department) ? [department] : [];
}

function availabilityReport(scope, year, week, role = state.role) {
  if (!availabilityScopes(role).includes(scope) || !Timetable.years.includes(year)
    || !Number.isInteger(week) || week < 1 || week > Timetable.weekCount) return null;

  const members = Object.keys(PEOPLE).filter(id => canUseTimetable(id) && DEPARTMENTS.includes(deptOf(id))
    && (scope === 'all' || deptOf(id) === scope));
  const occupied = new Map();
  let recorded = 0;
  for (const id of members) {
    const courses = Timetable.coursesFor(state.timetable, id, year);
    if (!courses.length) continue;
    recorded++;
    const busy = new Set(Timetable.forWeek(courses, week).map(({ day, slot }) => `${day}/${slot}`));
    for (const key of busy) occupied.set(key, (occupied.get(key) || 0) + 1);
  }
  const total = members.length, unknown = total - recorded;
  const slot = (day, period) => {
    const busy = occupied.get(`${day}/${period}`) || 0;
    const free = recorded - busy;
    const status = unknown || !total ? 'unknown' : !busy ? 'common' : free ? 'partial' : 'busy';
    return { free, busy, unknown, status };
  };
  return { total, recorded, unknown, slot };
}
