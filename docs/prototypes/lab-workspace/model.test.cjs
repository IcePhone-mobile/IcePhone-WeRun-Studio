'use strict';
const test = require('node:test');
const strict = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');

function setup(){
  const domStub={querySelector:()=>({addEventListener(){}}),querySelectorAll:()=>[],addEventListener(){}};
  const ctx=vm.createContext({document:domStub,assert:strict});
  const read=(file)=>fs.readFileSync(path.join(__dirname,file),'utf8');
  vm.runInContext(read('model.js'),ctx);
  vm.runInContext(read('app.js').split('const previewView=')[0],ctx);
  return (code)=>vm.runInContext(code,ctx);
}

test('department project visibility never grants access to another member’s tasks',()=>setup()(`
  assert.ok(state.projects.every(p=>p.members.length>0&&new Set(p.members).size===p.members.length));
  assert.ok(state.tasks.every(t=>t.state==='unassigned'?t.owner===null&&!!t.project:MEMBER_IDS.includes(t.owner)&&(!t.project||project(t.project).members.includes(t.owner))));
  state.role='xu';
  assert.equal(canProject(project('p1')),true);
  assert.equal(canTask(task('t1')),false);
  assert.equal(canProject(project('p2')),true);
  assert.ok(projectDetail(project('p2')).includes('尚未加入'));
  assert.ok(!projectDetail(project('p2')).match(/参与成员|项目进度|核对实验台编号/));
  assert.equal(canProject(project('p3')),false);
  assert.equal(canProject(project('p4')),false);
  assert.equal(canTask(task('t9')),false);
  assert.equal(todos().find(t=>t.id==='t7').from,'任务 · 独立任务');
  assert.ok(todos().every(t=>t.type!=='project'));
`));

test('creation validates exact cardinality and authorized candidates',()=>setup()(`
  const data=(arr)=>({getAll:()=>arr});
  assert.throws(()=>readMembers(data([]),'member'),/至少选择/);
  assert.throws(()=>readMembers(data(['member','member']),'member'),/成员选择无效/);
  assert.throws(()=>readMembers(data(['teacher']),'invite'),/成员选择无效/);
  assert.deepEqual(readMembers(data(['song','member']),'member'),['song','member']);
  assert.throws(()=>readOwner(data([]),MEMBER_IDS),/请选择/);
  assert.throws(()=>readOwner(data(['member','xu']),MEMBER_IDS),/请选择/);
  assert.throws(()=>readOwner(data(['xu']),project('p2').members),/请选择/);
  assert.equal(readOwner(data(['song']),project('p2').members),'song');
`));

test('alerts fan out only to recipients and never make project todos',()=>setup()(`
  const p=project('p1');
  const count=todos('member').length;
  queueSystem('project',p,['member','xu','member']);
  assert.equal(mySystemAlerts().length,1);
  assert.equal(canOpenSystem(mySystemAlerts()[0]),true);
  assert.equal(todos('member').length,count);
  state.role='xu';assert.equal(mySystemAlerts().length,1);
  state.role='song';assert.equal(mySystemAlerts().length,0);
`));

test('rescheduling and reassignment invalidate old alert actions',()=>setup()(`
  const t=task('t7');
  queueSystem('task',t,[t.owner]);
  state.role='xu';const old=mySystemAlerts()[0];assert.ok(canOpenSystem(old));
  t.owner='song';withdrawSystems('task',t.id);queueSystem('task',t,[t.owner]);
  assert.equal(canOpenSystem(old),false);assert.ok(old.hidden);
  assert.equal(todos().some(x=>x.id===t.id),false);
  state.role='song'; assert.equal(mySystemAlerts().length,1);assert.ok(canOpenSystem(mySystemAlerts()[0]));
  const m=meeting('m1');state.role='member';
  queueSystem('meeting',m,['member']);withdrawSystems('meeting',m.id);queueSystem('reschedule',m,['member']);
  assert.equal(mySystemAlerts().filter(canOpenSystem).length,1);
  assert.equal(mySystemAlerts().find(canOpenSystem).kind,'reschedule');
  withdrawSystems('meeting',m.id);assert.equal(mySystemAlerts().filter(canOpenSystem).length,0);
`));

test('independent tasks do not change project progress or project-filtered stats',()=>setup()(`
  state.role='lead';
  assert.equal(taskLocked(task('t7')),false);
  assert.equal(projectTasks('p1').some(t=>t.id==='t7'),false);
  assert.ok(scopedTasks().some(t=>t.id==='t7'));
  state.statsFilter.project='standalone';assert.ok(scopedTasks().length);assert.ok(scopedTasks().every(t=>!t.project));
  state.statsFilter.project='p1';assert.ok(scopedTasks().length);assert.ok(scopedTasks().every(t=>t.project==='p1'));
`));

test('text and date validation keep whitespace and limits consistent',()=>setup()(`
  const text=(value)=>({get:()=>value});
  assert.throws(()=>readText(text(' \u3000 '),'name'),/请填写/);
  assert.throws(()=>readText(text('甲\\n乙'),'name'),/单行/);
  assert.throws(()=>readText(text('甲'.repeat(101)),'venue'),/最多 100/);
  assert.throws(()=>readText(text('甲'.repeat(1501)),'goal'),/最多 1500/);
  assert.throws(()=>readText(text('甲'+String.fromCharCode(0)+'乙'),'goal'),/控制字符/);
  assert.equal(readText(text('  甲\\r\\n乙  '),'goal'),'甲\\n乙');
  assert.throws(()=>future(text('2027-02-29T14:00'),'due'),/有效的日期/);
  assert.throws(()=>future(text(NOW),'due'),/晚于/);
  assert.equal(future(text('2026-12-24T14:00'),'due'),'2026-12-24T14:00');
`));


test('assignee scope follows the acting manager, not the project participant departments',()=>setup(`
  const p=project('p1');p.members.push('yu');
  state.role='lead';
  assert.deepEqual(assignableIds(p.dept,p),['member','xu','song']);
  assert.equal(assignableIds(TASK_DEPT).includes('yu'),false);
  assert.equal(canManageWork(COLLAB_SCOPE),false);
  assert.equal(canManageWork('IcePhone'),false);
  assert.equal(readScope({get:()=>COLLAB_SCOPE},PROJECT_SCOPES),TASK_DEPT);
  assert.throws(()=>addAssigneeToProject(project('p2'),'yu'),/不能加入/);
  state.role='teacher';
  assert.throws(()=>readScope({get:()=>''},PROJECT_SCOPES),/选择/);
  assert.equal(readScope({get:()=>COLLAB_SCOPE},PROJECT_SCOPES),COLLAB_SCOPE);
  assert.ok(assignableIds(TASK_DEPT,p).includes('yi'));
  assert.ok(assignableIds(TASK_DEPT,p).includes('wang'));
  const before=project('p2').dept;addAssigneeToProject(project('p2'),'yu');addAssigneeToProject(project('p2'),'yu');
  assert.equal(project('p2').dept,before);
  assert.equal(project('p2').members.filter(id=>id==='yu').length,1);
  assert.equal(state.systemAlerts.filter(n=>n.type==='project'&&n.role==='yu').length,1);
`));

test('competing claims produce a single executor, private loser message and one system reminder',()=>setup(`
  const t=task('t8');
  assert.equal(t.owner,null);
  assert.equal(todos().some(x=>x.id===t.id),false);
  const a=requestClaim(t);
  assert.throws(()=>requestClaim(t),/已申请过/);
  assert.equal(state.systemAlerts.length,0);
  state.role='xu';const b=requestClaim(t);
  assert.ok(!taskDetail(t).includes(nameOf('member')));
  state.role='lead';
  assert.equal(todos().filter(x=>x.id===t.id&&x.tag==='认领待审批').length,1);
  decideClaim(t,a,true);
  assert.throws(()=>decideClaim(t,b,true),/不可审批/);
  assert.equal(t.owner,'member');assert.equal(t.state,'todo');assert.equal(a.status,'approved');assert.equal(b.status,'closed');
  assert.equal(state.systemAlerts.filter(n=>n.type==='task'&&n.target===t.id).length,1);
  assert.equal(todos().some(x=>x.id===t.id),false);
  state.role='xu';assert.equal(canTask(t),false);assert.equal(mySystemAlerts().length,0);
  assert.ok(visibleNotices().some(n=>n.title==='认领申请已关闭'&&!n.route&&!n.detail.includes(nameOf('member'))));
  state.role='member';assert.ok(canTask(t));assert.ok(todos().some(x=>x.id===t.id));assert.ok(canOpenSystem(mySystemAlerts()[0]));
  assert.ok(!taskDetail(t).includes(nameOf('xu')));
`));

test('claim by a cross-department participant on a department project requires teacher approval',()=>setup(`
  const t=task('t8');project(t.project).members.push('yu');
  state.role='yu';const c=requestClaim(t);
  state.role='lead';assert.equal(canDecideClaim(t,c),false);
  assert.equal(todos().some(x=>x.id===t.id),false);
  assert.throws(()=>decideClaim(t,c,true),/不可审批/);
  state.role='teacher';assert.ok(canDecideClaim(t,c));
  assert.throws(()=>decideClaim(t,c,false,'  '),/拒绝原因/);
  decideClaim(t,c,false,'本次先安排设备联调。');assert.equal(t.owner,null);assert.equal(t.state,'unassigned');
  state.role='yu';assert.throws(()=>requestClaim(t),/已申请过/);
  assert.ok(visibleNotices().some(n=>n.detail==='本次先安排设备联调。'));
  state.role='moon';assert.ok(canProject(project(t.project)));
  assert.throws(()=>requestClaim(t),/不开放认领/);
`));

test('canceling an unassigned task closes claims without generating assignment or history for a null owner',()=>setup(`
  const t=task('t8'), c=requestClaim(t);state.role='lead';
  cancelWork(t,'范围已调整。','随项目结项取消');
  assert.equal(c.status,'closed');assert.equal(t.state,'canceled');assert.equal(t.owner,null);
  assert.equal(state.systemAlerts.length,0);assert.ok(state.history.every(h=>h.assigned));
  assert.throws(()=>decideClaim(t,c,true),/不可审批/);
  assert.ok(!scopedTasks().includes(t));
`));

test('reopen and waiver require reason, correct state, management rights and a still-open project',()=>setup(`
  const done=task('t10'), canceled=task('t6'), p=project('p2');
  assert.throws(()=>reopenTask(done,'成员尝试重开'),/不可重开/);
  assert.throws(()=>waiveRequired(canceled,'成员尝试调整'),/不可调整/);
  state.role='lead';assert.throws(()=>reopenTask(done,' '),/重开原因/);
  assert.throws(()=>waiveRequired(canceled,' '),/调整原因/);
  assert.equal(canceled.required,true);assert.equal(done.state,'done');
  assert.ok(!canReopen(task('t7')));
  assert.ok(canWaive(canceled));waiveRequired(canceled,'已在其它交付覆盖。');
  assert.equal(canceled.state,'canceled');assert.equal(canceled.required,false);
  assert.ok(canceled.logs.some(x=>x.actor==='lead'&&x.time===NOW&&x.detail.includes('必需 → 选做')));
  reopenTask(done,'复检发现缺项。');assert.equal(done.owner,'song');assert.equal(done.state,'todo');assert.equal(done.doneAt,null);assert.equal(done.result,null);
  assert.ok(done.logs.some(x=>x.detail==='编号与归档记录一致。'));
  assert.ok(done.logs.some(x=>x.actor==='lead'&&x.time===NOW&&x.detail.includes('复检发现缺项')));
  assert.equal(state.systemAlerts.length,0);assert.ok(todos('song').some(r=>r.id===done.id));
  p.closed=true;canceled.required=true;done.state='done';
  assert.throws(()=>reopenTask(done,'已结项不能重开'),/不可重开/);
  assert.throws(()=>waiveRequired(canceled,'已结项不能调整'),/不可调整/);
`));

test('task statistics include unassigned tasks, exclude canceled ones, and use due date without cross-scope duplication',()=>setup(`
  state.role='teacher';
  const done=task('t3');done.due='2026-11-30T14:00';done.doneAt='2026-12-02T10:00';
  assert.ok(scopedTasks().some(t=>t.id==='t7'));
  assert.ok(scopedTasks().some(t=>t.id==='t8'));
  assert.ok(scopedTasks().every(t=>!['t3','t6','t9'].includes(t.id)));
  state.statsFilter.period='previous';assert.ok(scopedTasks().some(t=>t.id==='t3'&&lateDone(t)));
  state.statsFilter.period='month';state.statsFilter.dept=COLLAB_SCOPE;
  assert.deepEqual(scopedTasks().map(t=>t.id),['t9']);
  state.role='lead';assert.equal(scopedTasks().length,0);
`));
