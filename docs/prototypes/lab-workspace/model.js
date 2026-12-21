'use strict';
const NOW = '2026-12-18T14:00';
const DEPARTMENTS = ['IcePhone', 'WeRun'];
const COLLAB_SCOPE = '合作项目';
const PROJECT_SCOPES = [...DEPARTMENTS, COLLAB_SCOPE];
const TASK_DEPT = 'WeRun';
const DEMO_DEPTS = { member: TASK_DEPT, lead: TASK_DEPT, xu: TASK_DEPT, song: TASK_DEPT, moon: TASK_DEPT, yu: 'IcePhone', yi: 'IcePhone' };
const PEOPLE = { member: '林予安', lead: '周知远', xu: '许知行', song: '宋时微', teacher: '周明辉', moon: '苏晓月', yu: '陈皓宇', yi: '林嘉怡', wang: '王振' };
const ROLES = { member: '普通成员', lead: '部门负责人', teacher: '管理员/教师' };
const MEMBER_IDS = ['member','xu','song'];
const DEMO_ROLES = {...ROLES, xu:'普通成员', song:'普通成员', yu:'普通成员', yi:'普通成员', moon:'普通成员', wang:ROLES.teacher};
const isTeacher = (role) => DEMO_ROLES[role] === ROLES.teacher;
const canUseTimetable = (role) => Object.hasOwn(DEMO_ROLES,role) && !isTeacher(role);
const TASK_STATES = { unassigned: ['待分派','gray'], todo: ['待执行','gray'], doing: ['进行中','blue'], review: ['待审核','blue'], returned: ['已退回','amber'], done: ['已完成','teal'], canceled: ['已取消','gray'] };
const ATTEND = { absent: ['未签到','gray'], normal: ['已签到','teal'], pending: ['补签待审','amber'], makeup: ['已补签','teal'], rejected: ['补签退回','amber'], leave: ['已请假','gray'] };
const dueSoon = '2026-12-20T14:00';
const date = (day, time='18:00') => `2026-12-${day}T${time}`;
const stamp = (s, year=false) => s ? `${year ? s.slice(0,4)+'-' : ''}${s.slice(5,10)} ${s.slice(11,16)}` : '—';
const dateLabel = (s) => s ? `${Number(s.slice(5,7))} 月 ${Number(s.slice(8,10))} 日` : '—';
const nameOf = (id) => PEOPLE[id] || '—';
const roster = (rows) => Object.fromEntries(rows.map(([id, response, signed=false])=>[id,{ response,signed,makeup:null }]));
const outputNeed = { '组会':'周报', '内部集会':'', '交流预约':'交流成果' };
const event = (actor, label, detail='', time=NOW) => ({actor,label,detail,time});
function seed(){
  const common={ project:'p1', dept:TASK_DEPT,  owner:'member', required:true, state:'todo', result:null, doneAt:null };
  return { seq:10, timetable:Timetable.seed(), availability:{scope:'all',year:Timetable.defaultYear,week:Timetable.defaultWeek}, role:'member', memberDepts:{...DEMO_DEPTS}, nav:'work', module:'todo', route:null, todoTab:'current', order:'soon', stats:'tasks', statsFilter:{dept:TASK_DEPT,project:'all',meetingDept:'all',period:'month'}, metric:'all', noticesRead:[], history:[], systemAlerts:[],
    projects:[
      {id:'p1',members:['member','xu','song'],name:'冬季实验台联调',dept:TASK_DEPT, goal:'完成移动端与实验台的联调验收，方便下一批成员复现环境。', deliverable:'联调记录、可复现步骤和验收清单。',due:date(24),closed:false,logs:[event('lead','发起项目','需要负责人验收后结项。',date(15,'10:00'))]},
      {id:'p2',members:['member','song'],name:'实验室设备台账',dept:TASK_DEPT,goal:'核对公共实验设备与使用记录。',deliverable:'设备清单及缺项说明。',due:date(25),closed:false,logs:[event('lead','发起项目','',date(12,'10:00'))]},
      {id:'p3',members:['yu'],name:'IcePhone 测试设备核对',dept:'IcePhone',goal:'核对应用兼容性测试所用设备。',deliverable:'设备型号与系统版本清单。',due:date(26),closed:false,logs:[event('teacher','发起项目')]},
      {id:'p4',members:['song','yu'],name:'跨部门移动端走查',dept:COLLAB_SCOPE,goal:'共同检查不同系统的通知展示。',deliverable:'双端走查结果。',due:date(26),closed:false,logs:[event('teacher','发起项目')]}
    ],
    tasks:[
      {...common,id:'t1',name:'完善接口联调记录',state:'returned',goal:'补齐两条失败请求的复现和处理记录。',deliverable:'联调记录 · 含复现步骤、错误码与处理结果',due:date(18),result:'第一版联调记录，已覆盖成功请求。',returnReason:'请补充失败请求的错误码、复现步骤，以及修复后的对照结果。',logs:[event('lead','分派给林予安','',date(15,'10:15')),event('member','提交成果','第一版联调记录，已覆盖成功请求。',date(17,'13:15')),event('lead','退回成果','请补充失败请求的错误码、复现步骤，以及修复后的对照结果。',date(17,'16:40'))]},
      {...common,id:'t2',name:'整理设备异常样例',state:'review',owner:'xu',goal:'收集实验台的设备连接异常。',deliverable:'异常样例清单与截图说明',due:date(20),result:'已整理断连、超时两类样例。',logs:[event('xu','提交成果','已整理断连、超时两类样例。',date(17,'11:00'))]},
      {...common,id:'t3',name:'编写环境复现步骤',state:'done',owner:'song',goal:'让新成员可以从空环境复现实验。',deliverable:'环境初始化与复现手册',due:date(16),result:'已按空环境验证。',doneAt:date(17,'10:00'),logs:[event('lead','审核通过','超出原截止时间。',date(17,'10:00'))]},
      {...common,id:'t4',name:'补录设备校验日期',project:'p2',required:false,state:'doing',goal:'核对台账中缺失的校验日期。',deliverable:'带校验日期的设备列表',due:date(17),logs:[event('member','开始执行','',date(16,'10:00'))]},
      {...common,id:'t5',name:'核对实验台编号',project:'p2',required:false,goal:'检查实验台编号和铭牌。',deliverable:'已确认的编号清单',due:date(24),owner:'song',logs:[event('lead','分派给宋时微','',date(16,'10:00'))]},
      {...common,id:'t7',project:null,required:false,name:'核对实验室值班表',owner:'xu',goal:'核实节前值班安排和联系方式。',deliverable:'核对后的值班清单',due:date(22),logs:[event('lead','分派给许知行','独立任务',date(17,'11:00'))]},
      {...common,id:'t8',owner:null,assignmentMode:'claim',claims:[],required:false,name:'核对实验台试运行清单',state:'unassigned',goal:'补齐用例覆盖表。',deliverable:'确认后的试运行检查项。',due:date(24),logs:[event('lead','开放认领')]},
      {...common,id:'t9',owner:null,assignmentMode:'claim',claims:[],required:false,project:'p4',dept:COLLAB_SCOPE,name:'校对双端系统通知文案',state:'unassigned',goal:'核对锁屏文案是否一致。',deliverable:'双端文案对照清单。',due:date(25),logs:[event('teacher','开放认领')]},
      {...common,id:'t10',name:'复核已归档校验记录',project:'p2',state:'done',owner:'song',goal:'确认已归档的校验记录。',deliverable:'复核记录。',due:date(20),result:'编号与归档记录一致。',doneAt:date(17),logs:[event('song','提交成果','编号与归档记录一致。'),event('lead','审核通过')]},
      {...common,id:'t6',name:'整理备用线缆清单',project:'p2',state:'canceled',required:true,goal:'记录备用线缆型号。',deliverable:'线缆清单',due:date(23),logs:[event('lead','取消子任务','并入设备台账。',date(17,'09:00'))]}
    ],
    meetings:[
      {id:'m1',name:'WeRun 第 12 次组会',dept:TASK_DEPT,type:'组会',start:date(21,'16:00'),end:date(21,'17:00'),venue:'实验楼 B402',agenda:'各成员同步联调进度，确认本周阻塞和会后行动项。',attendees:roster([['member','invited'],['xu','accepted'],['song','invited']]),canceled:false,revision:0,output:null,logs:[event('lead','发出会议邀请','3 位受邀成员',date(17,'15:00'))]},
      {id:'m2',name:'移动端接口对齐会',dept:TASK_DEPT,type:'内部集会',start:date(18,'13:55'),end:date(18,'14:30'),venue:'实验楼 B402',agenda:'对齐 App 列表、详情与待办联动的接口字段。',attendees:roster([['member','accepted'],['xu','accepted',true],['song','accepted',true]]),canceled:false,revision:0,output:null,logs:[event('lead','发出会议邀请','3 位受邀成员',date(16,'09:00'))]},
      {id:'m3',name:'实验台校准交流',dept:TASK_DEPT,type:'交流预约',start:date(17,'15:00'),end:date(17,'16:00'),venue:'实验楼 A207',agenda:'对比新版校准流程，明确下一次验证方案。',attendees:roster([['member','accepted'],['xu','accepted',true],['song','leave']]),canceled:false,revision:0,output:null,logs:[event('lead','发出会议邀请','3 位受邀成员',date(15,'12:00'))]},
      {id:'m4',name:'WeRun 第 11 次组会',dept:TASK_DEPT,type:'组会',start:date(11,'15:00'),end:date(11,'16:00'),venue:'实验楼 B402',agenda:'实验环境搭建与联调准备。',attendees:roster([['member','accepted',true],['xu','accepted',true],['song','accepted',true]]),canceled:false,revision:0,output:{content:'环境搭建完成，已核对依赖与账号访问。',minutes:'下周集中联调。',action:'齐备设备台账。',time:date(11,'17:00')},logs:[event('lead','提交并归档周报','',date(11,'17:00'))]},
      {id:'m5',name:'IcePhone 真机测试复盘',dept:'IcePhone',type:'内部集会',start:date(16,'15:00'),end:date(16,'16:00'),venue:'实验楼 A207',agenda:'回顾真机验证结果，确认后续兼容性检查。',attendees:roster([['yu','accepted',true],['yi','accepted',true]]),canceled:false,revision:0,output:null,logs:[event('teacher','发出会议邀请','2 位受邀成员',date(15,'15:00'))]}
    ],
    notices:[{id:'n1',role:'all',route:null,title:'实验室门禁维护通知',detail:'12 月 19 日 09:00–11:00 维护，请提前安排进出。此消息仅供知悉。',time:date(17,'10:00')}]
  };
}
let state = seed();
const project = (id) => state.projects.find(p=>p.id===id);
const task = (id) => state.tasks.find(t=>t.id===id);
const meeting = (id) => state.meetings.find(m=>m.id===id);
const deptOf = (role) => state.memberDepts[role];
const meetingDepartments = (role=state.role) => isTeacher(role)?DEPARTMENTS:role==='lead'&&DEPARTMENTS.includes(deptOf(role))?[deptOf(role)]:[];
const canManageMeeting = (dept,role=state.role) => meetingDepartments(role).includes(dept);
const canManageMeetings = (role=state.role) => meetingDepartments(role).length>0;
const meetingInviteIds = (role=state.role) => canManageMeetings(role)
  ? Object.keys(PEOPLE).filter(id=>id!==role&&!isTeacher(id)&&DEPARTMENTS.includes(deptOf(id))&&(isTeacher(role)||deptOf(id)===deptOf(role)))
  : [];
const personLabel = (id) => `${nameOf(id)} · ${deptOf(id) || '管理员／教师'}`;
const canCreateWork = (role=state.role) => role==='lead' || isTeacher(role);
const canManageWork = (scope,role=state.role) => isTeacher(role) || (role==='lead' && scope===deptOf(role));
const assignableIds = (scope,p=null,role=state.role) => {
  if(!canManageWork(scope,role))return [];
  return Object.keys(PEOPLE).filter(id=>isTeacher(role)||(deptOf(id)===scope&&(!p||p.members.includes(id))));
};
const inProject = (p,role=state.role) => !!p?.members.includes(role);
const openClaim = (t,role=state.role) => !!t && t.state==='unassigned' && !t.owner && !!t.project && !taskLocked(t) && !canManageWork(t.dept,role) && inProject(taskProject(t),role) && Object.hasOwn(PEOPLE,role);
const canTask = (t,role=state.role) => !!t && (canManageWork(t.dept,role) || t.owner===role || openClaim(t,role));
const workManagers = (scope) => Object.keys(PEOPLE).filter(role=>canManageWork(scope,role));
const taskProject = (t) => t.project ? project(t.project) : undefined;
const taskScope = (t) => taskProject(t)?.name || '独立任务';
const taskLocked = (t) => !!taskProject(t)?.closed;
const projectTasks = (id) => state.tasks.filter(t=>t.project===id);
const canProject = (p) => !!p && (canManageWork(p.dept) || inProject(p) || deptOf(state.role)===p.dept);
const canMeeting = (m) => !!m && (canManageMeeting(m.dept) || Object.hasOwn(m.attendees,state.role));
const activeTask = (t) => !['done','canceled'].includes(t.state);
const overdue = (t) => activeTask(t) && t.due<NOW;
const lateDone = (t) => t.state==='done' && t.doneAt>t.due;
const meetingPhase = (m) => m.canceled ? ['已取消','gray'] : m.end<=NOW ? ['已结束','gray'] : m.start<=NOW ? ['签到开放','teal'] : ['未开始','blue'];
const attendance = (a) => a?.response==='leave' ? 'leave' : a?.signed ? 'normal' : a?.makeup?.state || 'absent';
const outputLabel = (m) => outputNeed[m.type] || '会议产出';
const pct = (n,d) => d===0 ? '—' : `${Math.round(n/d*100)}%`;
function rolledUp(m){
  const a=Object.values(m.attendees).filter(v=>v.response!=='leave');
  return {expected:a.length,normal:a.filter(v=>v.signed).length,makeup:a.filter(v=>v.makeup?.state==='makeup' && !v.signed).length};
}
function todos(role=state.role){
  const list=[];
  const add=(type,id,title,tag,due,from,icon,tone,detail)=>list.push({type,id,title,tag,due,from,icon,tone,detail});
  for (const t of state.tasks) {
    if (!activeTask(t)) continue;
    const from=`任务 · ${taskScope(t)}`;
    const pending=(t.claims||[]).filter(c=>canDecideClaim(t,c,role));
    if(pending.length)add('task',t.id,t.name,'认领待审批',pending[0].requestedAt,from,'clipboard','blue',`${pending.length} 条待处理申请`);
    if(t.state==='review' && canManageWork(t.dept,role)) add('task',t.id,t.name,'待审核',t.due,from,'clipboard','blue',`提交人：${nameOf(t.owner)}`);
    else if(t.owner===role && t.state!=='review') {
      const tag=t.state==='returned'?'待重新提交':overdue(t)?'已逾期':t.state==='todo'?'待执行':t.due<=dueSoon?'即将到期':'';
      if(tag) add('task',t.id,t.name,tag,t.due,from,'clipboard',tag==='待执行'?'blue':'amber','');
    }
  }
  for(const m of state.meetings){
    if(m.canceled) continue;
    const a=m.attendees[role], from=`会议 · ${m.type}`;
    if(a && m.end>NOW){
      if(a.response==='invited')add('meeting',m.id,m.name,m.revision?'改期待确认':'待回应',m.start,from,'calendar','blue','');
      else if(a.response==='accepted' && !a.signed && m.start<=NOW) add('meeting',m.id,m.name,'可签到',m.end,from,'checkCircle','teal','签到窗口关闭时间');
    }
    if(canManageMeeting(m.dept,role)){
      const pending=Object.entries(m.attendees).filter(([,v])=>v.makeup?.state==='pending');
      if(pending.length) add('meeting',m.id,m.name,'补签待审',pending[0][1].makeup.requested,from,'checkCircle','amber',`${pending.length} 人待审批`);
      if(m.end<=NOW && !m.output && outputNeed[m.type])add('meeting',m.id,m.name,`待提交${outputLabel(m)}`,m.end,from,'file','blue','');
    }
  }
  return list;
}
function log(rec,label,detail=''){rec.logs.push(event(state.role,label,detail));}
function handled(type,rec,tag,assigned=state.role){
  if(!assigned)return;
  state.history.unshift({type,id:rec.id,title:rec.name,tag,assigned,due:NOW,from:type==='task'?`任务 · ${taskScope(rec)}`:`会议 · ${rec.type}`,icon:type==='task'?'clipboard':'calendar',tone:'gray',detail:''});
}
function notice(role,title,detail,route=null){state.notices.unshift({id:`n${++state.seq}`,role,title,detail,route,time:NOW});}
function check(condition,message){if(!condition) throw new Error(message);}

const systemCopies = {
  project: ['你被加入一个项目','打开 IcePhone 查看项目安排。'],
  task: ['你有一项新任务','打开 IcePhone 查看任务和截止时间。'],
  meeting: ['你收到一条会议邀请','打开 IcePhone 查看会议信息并回应。'],
  reschedule: ['会议时间已更新','打开 IcePhone 查看新安排并重新确认。']
};
function queueSystem(kind, rec, recipients){
  const type=kind==='reschedule'?'meeting':kind;
  for(const role of new Set(recipients))state.systemAlerts.unshift({id:`push${++state.seq}`,kind,type,target:rec.id,role,read:false,hidden:false,invalid:false,time:NOW});
}
function withdrawSystems(type,id){
  for(const n of state.systemAlerts)if(n.type===type&&n.target===id){n.invalid=true;n.hidden=true;}
}
const mySystemAlerts=()=>state.systemAlerts.filter(n=>n.role===state.role);
function canOpenSystem(n){
  if(!n||n.role!==state.role||n.invalid)return false;
  if(n.type==='project')return canProject(project(n.target));
  if(n.type==='task')return canTask(task(n.target));
  return canMeeting(meeting(n.target));
}


function claimOf(t,role=state.role){return (t?.claims||[]).find(c=>c.applicant===role);}
function requestClaim(t){
  check(openClaim(t),'该子任务已分派或已不开放认领。');
  check(!claimOf(t),'你已申请过该子任务。');
  const c={id:`c${++state.seq}`,applicant:state.role,status:'pending',requestedAt:NOW};
  (t.claims??=[]).push(c);log(t,'申请认领',nameOf(c.applicant));return c;
}
function canDecideClaim(t,c,role=state.role){
  if(!t)return false;
  const p=taskProject(t);
  return c?.status==='pending' && openClaim(t,c.applicant) && assignableIds(t.dept,p,role).includes(c.applicant);
}
function claimOutcome(t,c,status,reason=''){
  Object.assign(c,{status,decidedBy:state.role,decidedAt:NOW,reason});
  log(t,{approved:'通过认领',rejected:'拒绝认领',closed:'关闭认领申请'}[status],`${nameOf(c.applicant)}：待审核 → ${{approved:'已通过',rejected:'已拒绝',closed:'已关闭'}[status]}${reason?'；'+reason:''}`);
  if(status!=='approved')notice(c.applicant,status==='rejected'?'认领申请未通过':'认领申请已关闭',reason);
}
function closeClaims(t,why){
  for(const c of t.claims||[])if(c.status==='pending')claimOutcome(t,c,'closed',why);
}
function decideClaim(t,c,approve,why=''){
  check(canDecideClaim(t,c),'该子任务已分派或该申请不可审批。');
  if(!approve){check(why.trim(),'请填写拒绝原因。');claimOutcome(t,c,'rejected',why);return;}
  Object.assign(t,{state:'todo',owner:c.applicant});
  claimOutcome(t,c,'approved',why);closeClaims(t,'任务已不再开放认领。');
  queueSystem('task',t,[t.owner]);
}
function addAssigneeToProject(p,owner){
  if(!p||inProject(p,owner))return;
  check(isTeacher(state.role)&&assignableIds(p.dept,p).includes(owner)&&!p.closed,'此成员不能加入项目。');
  p.members.push(owner);log(p,'加入项目成员',`${nameOf(owner)} · 随任务指派加入`);queueSystem('project',p,[owner]);
}
function canReopen(t){
  const p=t&&taskProject(t);
  return !!p && !p.closed && canManageWork(p.dept) && t.state==='done' && inProject(p,t.owner) && Object.hasOwn(PEOPLE,t.owner);
}
function canWaive(t){
  const p=t&&taskProject(t);
  return !!p && !p.closed && canManageWork(p.dept) && t.state==='canceled' && t.required;
}
function reopenTask(t,why){
  check(canReopen(t),'该子任务不可重开。');check(why.trim(),'请填写重开原因。');
  const when=stamp(t.doneAt,true), previous=t.result;
  if(previous && !t.logs.some(x=>x.label.includes('提交成果')&&x.detail===previous))log(t,'重开前成果快照',previous);
  log(t,'重开子任务',`已完成 → 待执行；原完成时间：${when}；原因：${why}`);
  Object.assign(t,{state:'todo',doneAt:null,result:null,returnReason:null});
}
function waiveRequired(t,why){
  check(canWaive(t),'该子任务不可调整结项要求。');check(why.trim(),'请填写调整原因。');
  t.required=false;log(t,'调整结项要求',`必需 → 选做；原因：${why}`);
}
