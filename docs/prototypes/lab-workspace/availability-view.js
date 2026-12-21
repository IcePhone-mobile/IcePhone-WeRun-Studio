'use strict';

const availabilityLabel = scope => scope === 'all' ? '全部成员' : scope;
const availabilityStatus = { common: '均无课', partial: '部分', busy: '均有课', unknown: '待确认' };

function renderAvailability() {
  const scopes = availabilityScopes();
  const { scope, year, week } = state.availability;
  const selected = scopes.includes(scope) ? scope : scopes[0];
  const report = availabilityReport(selected, year, week);
  if (!report) return empty('无法查看成员空闲时间', '请切换到有权限的演示身份。', 'calendar');

  const { total, recorded, unknown } = report;
  const picker = (label, key, options, value) => `<label class="tt-select">${label}<select data-change="availability" data-id="${key}" data-focus="availability-${key}">${select(options, value)}</select></label>`;
  const controls = `<div class="av-fields">${picker('部门范围', 'scope', scopes.map(s => [s, availabilityLabel(s)]), selected)}${picker('学年', 'year', Timetable.years.map(y => [y, y]), year)}${picker('教学周', 'week', Array.from({ length: Timetable.weekCount }, (_, i) => [i + 1, `第 ${i + 1} 周`]), week)}</div>`;
  const cell = (day, slot) => {
    const { status, free, busy } = report.slot(day, slot);
    const label = availabilityStatus[status];
    const description = `${day} ${slotRange(slot)}，${label}，${free} 人无课，${busy} 人有课${unknown ? `，${unknown} 人课表缺失` : ''}`;
    return `<td aria-label="${E(description)}"><div class="av-cell av-${status}" aria-hidden="true"><strong>${label}</strong><small>${free}/${total}</small></div></td>`;
  };
  const grid = `<div class="tt-board"><table class="tt-grid" aria-label="${E(availabilityLabel(selected))}第 ${week} 周空闲时间"><thead><tr><th scope="col">时段</th>${Timetable.days.map(day => `<th scope="col" aria-label="${day}">${day.slice(1)}</th>`).join('')}</tr></thead>${Timetable.periods.map(({ label, slots }) => `<tbody><tr class="tt-period"><th scope="rowgroup" colspan="8">${label}</th></tr>${slots.map(slot => `<tr>${timetableSlotHeading(slot)}${Timetable.days.map(day => cell(day, slot)).join('')}</tr>`).join('')}</tbody>`).join('')}</table></div>`;
  return `<section class="tt-page" aria-labelledby="availability-heading">
    <div class="tt-heading"><div><p class="tt-kicker">按成员课表汇总</p><h3 id="availability-heading">成员空闲时间表</h3></div></div>
    ${controls}
    <div class="av-summary" aria-live="polite"><strong>${total} 人 · 已录课表 ${recorded} 人</strong>${unknown ? `<span>${unknown} 人未录入所选学年课表，空闲待确认</span>` : ''}</div>
    ${total ? `<p class="tt-note">格内数字为「已知无课人数 / 所选成员人数」，仅供排期参考，不包含会议或其他安排。</p>${grid}` : empty('该范围没有可汇总的成员', '请选择其他部门或联系管理员。', 'calendar')}
  </section>`;
}
