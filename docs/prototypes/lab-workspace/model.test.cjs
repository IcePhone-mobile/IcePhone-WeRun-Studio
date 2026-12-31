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
  vm.runInContext(read('timetable-model.js'),ctx);
  vm.runInContext(read('model.js'),ctx);
  vm.runInContext(read('availability-model.js'),ctx);
  vm.runInContext(read('timetable-view.js'),ctx);
  vm.runInContext(read('availability-view.js'),ctx);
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
  assert.match(renderTasks(),/data-act="reviewStats" data-id="tasks"/);
  showRole('teacher');
  assert.match(renderTasks(),/data-act="reviewStats" data-id="tasks"/);
  showRole('member');
  assert.doesNotMatch(renderTasks(),/任务统计/);
`));

test('teacher can schedule a meeting across departments with invite-only alerts',()=>setup()(`
  showRole('teacher');
  assert.match(renderMeetings(),/发起预约/);
  assert.match(renderMeetings(),/data-act="reviewStats" data-id="meetings"/);
  assert.ok(canMeeting(meeting('m1')) && canMeeting(meeting('m5')));
  assert.equal(canManageMeeting(COLLAB_SCOPE),false);
  let submit, fields;
  modal=(_title,html,_action,onSubmit)=>{fields=html;submit=onSubmit;};
  meetingForm('meetingNew');
  assert.match(fields,/name="meetingDept"/);
  assert.match(fields,/value="IcePhone"/);
  assert.match(fields,/value="WeRun"/);
  assert.doesNotMatch(fields,/value="teacher"|value="wang"/);
  const values={meetingDept:'IcePhone',name:'双部门联调',type:'内部集会',start:date(22,'16:00'),end:date(22,'17:00'),venue:'实验室',agenda:'联调安排'};
  const data=(overrides,invite)=>({get:k=>({...values,...overrides})[k],getAll:()=>invite});
  const initial=state.meetings.length;
  assert.throws(()=>submit(data({meetingDept:''},['member'])),/归属部门/);
  assert.throws(()=>submit(data({meetingDept:COLLAB_SCOPE},['member'])),/归属部门/);
  assert.throws(()=>submit(data({},[])),/至少选择/);
  assert.throws(()=>submit(data({},['member','member'])),/成员选择无效/);
  assert.throws(()=>submit(data({},['teacher'])),/成员选择无效/);
  assert.throws(()=>submit(data({end:date(22,'15:00')},['member'])),/晚于开始/);
  assert.equal(state.meetings.length,initial);
  assert.equal(state.systemAlerts.length,0);
  assert.match(submit(data({},['member','yu'])),/会议已预约/);
  const created=meeting(state.route.id);
  assert.equal(created.dept,'IcePhone');
  assert.equal(created.logs[0].actor,'teacher');
  assert.deepEqual(Object.keys(created.attendees),['member','yu']);
  assert.deepEqual(state.systemAlerts.map(a=>a.role).sort(),['member','yu']);
  for(const role of ['member','yu'])assert.equal(todos(role).filter(t=>t.id===created.id).length,1);
  assert.equal(todos('teacher').some(t=>t.id===created.id),false);
  assert.equal(todos('xu').some(t=>t.id===created.id),false);
  assert.equal(canMeeting(created),true);
  showRole('lead');
  assert.equal(canMeeting(created),false);
`));

test('meeting statistics constrain department, time, cancellation and drill-down',()=>setup()(`
  showRole('teacher');state.stats='meetings';
  state.statsFilter.dept=COLLAB_SCOPE;
  assert.match(renderStats(),/全部部门/);
  assert.equal(scopedMeetings().length,5);
  state.statsFilter.meetingDept='IcePhone';
  assert.deepEqual(scopedMeetings().map(m=>m.id),['m5']);
  assert.match(renderStats(),/IcePhone 真机测试复盘/);
  assert.doesNotMatch(renderStats(),/WeRun 第 12 次组会/);
  assert.match(meetingDetail(scopedMeetings()[0]),/IcePhone 真机测试复盘/);
  state.statsFilter.meetingDept='WeRun';
  assert.equal(scopedMeetings().length,4);
  meeting('m1').canceled=true;
  assert.equal(scopedMeetings().length,3);
  state.statsFilter.period='week';
  assert.deepEqual(scopedMeetings().map(m=>m.id),['m2','m3']);
  showRole('lead');state.stats='meetings';state.statsFilter.meetingDept='IcePhone';
  assert.doesNotMatch(renderStats(),/全部部门/);
  assert.ok(scopedMeetings().every(m=>m.dept==='WeRun'));
  assert.equal(canMeeting(meeting('m5')),false);
  showRole('member');state.stats='meetings';
  assert.match(renderStats(),/无权查看统计/);
  assert.equal(scopedMeetings().length,0);
  assert.doesNotMatch(renderMeetings(),/发起预约|会议统计/);
  assert.throws(()=>meetingForm('meetingNew'),/仅部门负责人或管理员/);
`));

test('department lead creates only within their department and cannot submit cross-department invitees',()=>setup()(`
  showRole('lead');
  let fields, submit;
  modal=(_title,html,_action,onSubmit)=>{fields=html;submit=onSubmit;};
  meetingForm('meetingNew');
  assert.match(fields,/会议归属部门：WeRun/);
  assert.doesNotMatch(fields,/name="meetingDept"|value="yu"|value="lead"/);
  const values={meetingDept:'IcePhone',name:'组会预约',type:'组会',start:date(23,'16:00'),end:date(23,'17:00'),venue:'实验室',agenda:'组会安排'};
  const data=(...ids)=>({get:k=>values[k],getAll:()=>ids});
  assert.throws(()=>submit(data('yu')),/成员选择无效/);
  assert.throws(()=>submit(data('lead')),/成员选择无效/);
  submit(data('member'));
  assert.equal(meeting(state.route.id).dept,'WeRun');
`));

test('todo keeps its original list and offers the timetable only to students',()=>setup(`
  for(const role of ['member','lead','teacher','wang']){
    showRole(role);
    const html=renderTodo();
    assert.match(html,/事项清单/);
    assert.match(html,/待处理/);
    assert.match(html,/已处理/);
    assert.doesNotMatch(html,/待办事项表/);
    assert.equal(html.includes('我的课表'),!isTeacher(role));
    go('timetable','');
    assert.equal(state.route?.type,isTeacher(role)?undefined:'timetable');
  }
  showRole('member');
  assert.match(renderTimetable(),/1-2 节，08:00–08:45/);
  assert.match(renderTimetable(),/11-12 节，20:45–22:30/);
`));

test('member availability is limited to teachers and department leads in their scope',()=>setup(`
  const { year, week }=state.availability;
  assert.doesNotMatch(renderTodo(),/成员空闲时间表/);
  assert.equal(availabilityReport('WeRun',year,week),null);
  go('availability','');assert.equal(state.route,null);
  showRole('lead');
  assert.match(renderTodo(),/成员空闲时间表/);
  assert.deepEqual(availabilityScopes(),['WeRun']);
  assert.equal(availabilityReport('all',year,week),null);
  assert.equal(availabilityReport('IcePhone',year,week),null);
  go('availability','');assert.equal(state.route.type,'availability');
  assert.match(renderAvailability(),/WeRun.*第 12 周空闲时间/);
  assert.doesNotMatch(renderAvailability(),/value="all"|value="IcePhone"/);
  for(const role of ['teacher','wang']){
    showRole(role);
    assert.match(renderTodo(),/成员空闲时间表/);
    assert.doesNotMatch(renderTodo(),/我的课表/);
    assert.deepEqual(availabilityScopes(),['all','IcePhone','WeRun']);
  }
`));

test('availability counts each member once and recalculates by department, year and week',()=>setup(`
  const { year, week }=state.availability;
  showRole('teacher');
  const selected=(scope='all',y=year,w=week)=>availabilityReport(scope,y,w);
  const all=selected(), ice=selected('IcePhone'), werun=selected('WeRun');
  assert.equal(all.total,7);assert.equal(all.total,ice.total+werun.total);
  assert.equal(all.recorded,7);
  assert.deepEqual(all.slot('周一','1-2'),{free:0,busy:7,unknown:0,status:'busy'});
  assert.deepEqual(all.slot('周一','7-8'),{free:6,busy:1,unknown:0,status:'partial'});
  assert.deepEqual(all.slot('周日','11-12'),{free:7,busy:0,unknown:0,status:'common'});
  assert.equal(ice.slot('周一','7-8').status,'common');
  assert.equal(selected('all',year,30).slot('周一','1-2').status,'common');
  assert.equal(selected('all',year,31),null);
  const otherYear=Timetable.years[0];
  assert.deepEqual(selected('IcePhone',otherYear).slot('周二','1-2'),{free:0,busy:0,unknown:2,status:'unknown'});
  const added=Timetable.normalizeCourse(['新增测试课程','周日','11-12',String(week)]);
  Timetable.save(state.timetable,'yu',otherYear,[{course:added}]);
  assert.deepEqual(selected('IcePhone',otherYear).slot('周日','11-12'),{free:0,busy:1,unknown:1,status:'unknown'});
  assert.deepEqual(selected('IcePhone',otherYear).slot('周日','9-10'),{free:1,busy:0,unknown:1,status:'unknown'});
  assert.equal(selected('IcePhone',otherYear,week+1).slot('周日','11-12').free,1);
  Timetable.save(state.timetable,'yu',year,[{course:added}]);
  assert.equal(selected('IcePhone').slot('周日','11-12').status,'partial');
  assert.equal(selected('WeRun').slot('周日','11-12').status,'common');
  assert.doesNotMatch(renderAvailability(),/新增测试课程|移动应用开发/);
`));
