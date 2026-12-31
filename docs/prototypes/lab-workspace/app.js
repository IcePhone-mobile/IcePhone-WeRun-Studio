'use strict';
const $ = (q) => document.querySelector(q);
const E = (s='') => String(s ?? '').replace(/[&<>"']/g, c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const icons={
  clipboard:'<rect x="5" y="5" width="14" height="17" rx="2"/><rect x="9" y="2.5" width="6" height="5" rx="1" fill="var(--card)"/><path d="m8.7 14 2 2 4.6-4.7"/>',calendar:'<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M7 3v4m10-4v4M3 10h18m-13 5h2m4 0h2m-8 3h2"/>',layers:'<path d="m12 3 9 5-9 5-9-5 9-5zm-9 9 9 5 9-5M3 16l9 5 9-5"/>',checkCircle:'<circle cx="12" cy="12" r="9"/><path d="m8 12 2.7 2.7L16 9.5"/>',chat:'<path d="M4 5h16a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H9l-5 4V5zM8 9h8m-8 4h5"/>',feed:'<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M8 8h8m-8 4h8m-8 4h5"/>',stats:'<path d="M4 4v16h16M8 16v-4m5 4V7m5 9V9"/>',user:'<circle cx="12" cy="8" r="3.3"/><path d="M5 20v-1a5 5 0 0 1 5-5h4a5 5 0 0 1 5 5v1"/>',bell:'<path d="M18 9a6 6 0 0 0-12 0v4c0 1.7-.7 2.8-2 4h16c-1.3-1.2-2-2.3-2-4V9m-8 11a2 2 0 0 0 4 0"/>',chev:'<path d="m9 6 6 6-6 6"/>',down:'<path d="m6 9 6 6 6-6"/>',back:'<path d="m14 6-6 6 6 6"/>',arrowUp:'<path d="M7 17 17 7M7 7h10v10"/>',plus:'<path d="M12 5v14M5 12h14"/>',clock:'<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',file:'<path d="M13 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V10zm0 0v7h7M8 14h8m-8 3h5"/>',info:'<circle cx="12" cy="12" r="9"/><path d="M12 11v5m0-8h.01"/>',rotate:'<path d="M4 11a8 8 0 1 1 2 6m-2-6V5m0 6h6"/>',pin:'<path d="M20 10c0 6-8 11-8 11s-8-5-8-11a8 8 0 1 1 16 0z"/><circle cx="12" cy="10" r="2.5"/>',download:'<path d="M12 3v12m-4-4 4 4 4-4M5 16v4h14v-4"/>',filter:'<path d="M4 7h16M7 12h10m-7 5h4"/>'
};
const svg=(id)=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[id]||icons.info}</svg>`;
const I=(id)=>`<span class="ico" aria-hidden="true">${svg(id)}</span>`;
const button=(text,act,id='',kind='outline',icon='')=>`<button type="button" class="${kind}" data-act="${act}" data-id="${E(id)}">${icon?I(icon):''}${E(text)}</button>`;
const act=button;
const pill=(label,tone='gray')=>`<span class="pill ${tone}">${E(label)}</span>`;
const iconTile=(i,tone='blue')=>`<span class="tile-icon ${tone}">${I(i)}</span>`;
const seg=(options,action,selected,label)=>`<nav class="segmented" aria-label="${E(label)}">${options.map(([id,name,icon])=>`<button type="button" data-act="${action}" data-id="${id}" aria-pressed="${selected===id}">${icon?I(icon):''}${name}</button>`).join('')}</nav>`;
const chip=(text,action,id,selected)=>`<button type="button" class="chip" data-act="${action}" data-id="${id}" aria-pressed="${selected===id}">${E(text)}</button>`;
const empty=(title,note='',icon='checkCircle')=>`<div class="empty">${I(icon)}<strong>${E(title)}</strong>${note?`<p>${E(note)}</p>`:''}</div>`;
const sec=(title,note='')=>`<div class="section-title"><h3>${E(title)}</h3>${note?`<small>${E(note)}</small>`:''}</div>`;
const kv=(pairs)=>`<dl class="kv">${pairs.map(([k,v])=>`<dt>${E(k)}</dt><dd>${E(v)}</dd>`).join('')}</dl>`;
const link=(label,action,id='')=>`<button class="link-row" type="button" data-act="${action}" data-id="${E(id)}">${E(label)}${I('chev')}</button>`;
const logs=(records)=>`<div class="panel block"><h3>变更记录</h3><ol class="timeline">${[...records].reverse().map(({time,actor,label,detail})=>`<li><b>${E(label)}</b><small>${stamp(time)} · ${E(nameOf(actor))}${detail?' · '+E(detail):''}</small></li>`).join('')}</ol></div>`;
const navs=[['messages','消息','chat'],['feed','动态','feed'],['work','协作','layers'],['stats','数据看板','stats'],['profile','我的','user']];
const isNavVisible=(id)=>id==='stats'?isTeacher(state.role):id==='reviewStats'?canCreateWork():true;
const modules=[['todo','待办','clipboard'],['tasks','任务','layers'],['meetings','会议','calendar']];
const sheet=$('#modal'), screen=$('#screen');
let submitForm=null, toastTimer=null, lastTrigger=null;
for(const i of document.querySelectorAll('i[data-icon]'))i.innerHTML=svg(i.dataset.icon);
function item({title,source,meta,tag='',tone='blue',tagTone=tone,icon='clipboard',type,id}){
  return `<button type="button" class="item" data-act="${type}" data-id="${E(id)}">${iconTile(icon,tone)}<span><span class="item-top"><strong>${E(title)}</strong>${tag?pill(tag,tagTone):''}</span>${source?`<small>${E(source)}</small>`:''}${meta?`<small>${E(meta)}</small>`:''}</span><span class="item-end" aria-hidden="true">${I('chev')}</span></button>`;
}
function actorButton(role){return `<button class="role-btn" data-act="rolePicker" aria-label="切换角色，当前${DEMO_ROLES[role]}"><span class="avatar ${role}">${nameOf(role)[0]}</span>${DEMO_ROLES[role]}${I('down')}</button>`;}
function visibleNotices(){return state.notices.filter(n=>(n.role===state.role||n.role==='all'));}
function render(keep=false){
  if(!isNavVisible(state.nav))jumpModule('todo');
  if((state.route?.type==='timetable'&&!canUseTimetable(state.role))||(state.route?.type==='availability'&&!availabilityScopes().length))state.route=null;
  const previousScroll = screen.scrollTop;
  const focusKey = keep ? document.activeElement?.dataset?.focus : null;
  const detail=state.route?.type, native=uiOn(), hiddenNav=uiAuth()||uiDetail();
  const device=screen.closest('.device'), header=$('#app-head'), nav=$('#nav');
  device.classList.toggle('fl-device',native);
  device.classList.toggle('fl-dark',native&&uiNight());
  device.classList.toggle('fl-auth',uiAuth());
  screen.classList.toggle('fl-screen',native);
  header.hidden=false;
  if(native){header.innerHTML=uiHeader();header.hidden=!header.innerHTML;}
  else{
    const statsPage=!detail&&state.nav==='reviewStats';
    const title={availability:'待办',timetable:'待办',task:'任务详情',project:'项目详情',meeting:'会议详情',notices:'知悉消息',system:'手机系统通知'}[detail]||(statsPage?(state.stats==='meetings'?'会议统计':'任务统计'):'协作');
    const unseen=visibleNotices().some(n=>!state.noticesRead.includes(`${state.role}:${n.id}`));
    header.innerHTML=`<div class="title-row ${detail||statsPage?'is-detail':''}"><div class="title-text">${detail||statsPage?`<button class="icon-btn" data-act="back" aria-label="返回">${I('back')}</button>`:''}<h2>${title}</h2></div><div class="head-actions">${!detail&&state.nav==='work'?`<button class="icon-btn" data-act="notices" aria-label="知悉消息${unseen?'（有新消息）':''}">${I('bell')}${unseen?'<span class="notice-dot"></span>':''}</button>`:''}${!detail&&state.nav==='work'?systemEntry():''}${actorButton(state.role)}</div></div>${!detail&&state.nav==='work'?seg(modules,'module',state.module,'协作模块'):''}`;
  }
  const pending=todos().length;
  nav.hidden=hiddenNav;
  nav.innerHTML=hiddenNav?'':navs.filter(([id])=>isNavVisible(id)).map(([id,label,icon])=>{
    const selected=state.nav===id;
    const count=id==='work'?pending:id==='messages'&&uiUnread()?1:0;
    const badge=count?`<span class="nav-count" aria-hidden="true">${count}</span>`:'';
    return `<button class="nav-button" type="button" data-act="nav" data-id="${id}" ${selected?'aria-current="page"':''} ${count?`aria-label="${label}，${count} ${id==='work'?'条待办':'条未读'}"`:''}><span class="fl-nav-content">${uiNavGlyph(icon,selected)}<span>${label}</span>${badge}</span></button>`;
  }).join('');
  device.classList.toggle('fl-with-nav',native&&!hiddenNav);
  $('#role-options').innerHTML=Object.entries(ROLES).map(([r,n])=>`<button type="button" data-act="role" data-id="${r}" aria-pressed="${state.role===r}">${n}</button>`).join('');
  const routes={availability:renderAvailability,timetable:renderTimetable,task:()=>taskDetail(task(state.route.id)),project:()=>projectDetail(project(state.route.id)),meeting:()=>meetingDetail(meeting(state.route.id)),notices:renderNotices,system:renderSystemAlerts};
  const work={todo:renderTodo,tasks:renderTasks,meetings:renderMeetings};
  screen.innerHTML=native?uiPage():detail?routes[detail]():state.nav==='work'?work[state.module]():renderStats();
  renderSystemBanner();
  screen.scrollTop=keep?previousScroll:0;
  const history=screen.querySelector('[data-ui-room-history]');
  if(history)history.scrollTop=history.scrollHeight;
  if(focusKey) screen.querySelector(`[data-focus="${focusKey}"]`)?.focus({preventScroll:true});
}
const orbits=`<svg class="hero-art" viewBox="0 0 216 142" preserveAspectRatio="xMaxYMid slice" aria-hidden="true"><g fill="none" stroke="currentColor"><path d="M63 128 203 12m-174 96 180-54m-132 82 65-132" stroke-opacity=".18" stroke-dasharray="3 5"/><ellipse cx="151" cy="72" rx="88" ry="38" transform="rotate(-29 151 72)" stroke-opacity=".64"/><ellipse cx="151" cy="72" rx="71" ry="55" transform="rotate(-29 151 72)" stroke-opacity=".38"/><ellipse cx="151" cy="72" rx="103" ry="51" transform="rotate(-29 151 72)" stroke-opacity=".25"/><circle cx="151" cy="72" r="19" stroke-opacity=".7"/><circle cx="151" cy="72" r="11" stroke-opacity=".38"/></g><g fill="currentColor"><circle cx="87" cy="99" r="4"/><circle cx="194" cy="35" r="3"/><circle cx="163" cy="113" r="2.5" opacity=".7"/><circle cx="151" cy="72" r="3"/></g></svg>`;
function hero(kicker,title,stats){return `<section class="hero">${orbits}<div class="hero-kicker">${I('layers')}${E(kicker)}</div><h3>${E(title)}</h3><div class="hero-caption">${stats.map(([num,label])=>`<span><b>${E(num)}</b>${E(label)}</span>`).join('<span class="sep" aria-hidden="true"></span>')}</div></section>`;}
function renderTodo(){
  const list=todos(), hist=state.history.filter(r=>r.assigned===state.role);
  const tables=(canUseTimetable(state.role)?link('我的课表','timetable'):'')+(availabilityScopes().length?link('成员空闲时间表','availability'):'');
  const selected=state.todoTab==='current'?[...list]:[...hist];
  if(state.order!=='recent' || state.todoTab==='current') selected.sort((a,b)=>(state.order==='soon'?1:-1)*a.due.localeCompare(b.due));
  return `${hero(`${deptOf(state.role)||'全部部门'} · 12 月 18 日 周五`,'我的待办',[[list.length,'待处理'],[list.filter(r=>r.due.startsWith(NOW.slice(0,10))).length,'今日相关']])}${tables?`<div class="tt-entry">${tables}</div>`:''}<div class="section-title"><h3>事项清单</h3><small>${E(nameOf(state.role))}的事项</small></div>
    <div class="tabbar"><div class="chips">${chip(`待处理 ${list.length}`,'todoTab','current',state.todoTab)}${chip(`已处理 ${hist.length}`,'todoTab','done',state.todoTab)}</div><label class="chip sort">${I('filter')}<select aria-label="待办排序" data-focus="todo-order" data-change="order"><option value="soon" ${state.order==='soon'?'selected':''}>${state.todoTab==='current'?'相关时间升序':'处理时间升序'}</option><option value="recent" ${state.order==='recent'?'selected':''}>${state.todoTab==='current'?'相关时间降序':'最近处理优先'}</option></select></label></div>
    <div class="list">${selected.length?selected.map(r=>item({...r,source:`${r.from} · ${nameOf(state.role)}`,meta:`${state.todoTab==='done'?'处理于':['补签待审','认领待审批'].includes(r.tag)?'申请于':r.tag==='待回应'||r.tag==='改期待确认'?'会议开始':'截止'} ${stamp(r.due)}${r.detail?' · '+r.detail:''}`})).join(''):empty(state.todoTab==='current'?'没有待处理事项':'暂无已处理事项','处理结果会随任务与会议更新。')}</div>`;
}
function renderTasks(){
  const visible=state.projects.filter(canProject), single=state.tasks.filter(t=>!t.project&&canTask(t));
  const manage=canCreateWork();
  const create=manage?`<div class="task-create actions">${act('新建项目','form','projectNew','outline small','plus')}${act('新建任务','form','standaloneNew','primary small','plus')}</div>`:'';
  const scope=isTeacher(state.role)?'全部项目 · 可跨部门指派':state.role==='lead'?`${deptOf(state.role)} · 部门管理`:'本部门全部项目与我参与的项目';
  return `<div class="group-page-head"><div><h3>项目与任务</h3><p>${E(scope)}</p></div></div>${create}${manage?link('任务统计','reviewStats','tasks'):''}${sec('项目',`${visible.length} 项`)}<div class="list">${visible.length?visible.map(p=>item({title:p.name,source:`${p.dept} · ${inProject(p)?'我参与':canManageWork(p.dept)?'可管理':'部门项目'}`,meta:`截止 ${stamp(p.due)}`,tag:p.closed?'已结项':'未结项',tone:p.closed?'teal':'blue',icon:'layers',type:'project',id:p.id})).join(''):empty('暂无可查看的项目')}</div>${sec('独立任务',`${single.length} 项`)}<div class="list">${single.length?single.map(t=>taskRow(t,`${t.dept} · 执行人 ${nameOf(t.owner)}`)).join(''):empty('暂无独立任务','独立任务无需关联项目。','clipboard')}</div>`;
}
function taskRow(t,source){return item({title:t.name,source,meta:`截止 ${stamp(t.due)}${overdue(t)?' · 当前逾期':lateDone(t)?' · 逾期完成':''}`,tag:TASK_STATES[t.state][0],tone:TASK_STATES[t.state][1],type:'task',id:t.id});}
const claimStateLabel={pending:'申请待审核',approved:'已通过',rejected:'申请未通过',closed:'申请已关闭'};
function projectDetail(p){
  if(!canProject(p))return empty('无权查看该项目','项目不在你的权限范围内。','info');
  const manage=canManageWork(p.dept), participant=inProject(p);
  const overview=`<section class="panel details">${pill(p.closed?'已结项':'未结项',p.closed?'teal':'blue')}<h3>${E(p.name)}</h3><p>${E(p.goal)}</p>${kv([['项目归属',p.dept],...(manage||participant?[['参与成员',p.members.map(nameOf).join('、')]]:[]),['交付要求',p.deliverable],['截止',stamp(p.due,true)]])}</section>`;
  if(!manage&&!participant)return overview+`<div class="msg block">你可以查看本部门项目概要；尚未加入该项目。</div>`;
  const all=projectTasks(p.id), tt=manage?all:all.filter(t=>t.owner===state.role), valid=tt.filter(t=>t.state!=='canceled'), done=valid.filter(t=>t.state==='done').length;
  const blocked=all.some(t=>t.required&&t.state!=='done'), available=manage?[]:all.filter(t=>openClaim(t));
  const actions=manage&&!p.closed?`<div class="actions">${act('新建子任务','form',`taskNew:${p.id}`,'primary','plus')}${!blocked&&valid.length?act('确认结项','form',`close:${p.id}`):''}</div><p class="hint">${blocked?'必需子任务尚未全部完成；已取消的必需项也会阻止结项。':!valid.length?'至少需要一项有效子任务后才能结项。':'未完成的选做事项会在结项时取消。'}</p>`:'';
  const progress=`<section class="panel block"><h3>${manage?'项目进度':'我的任务进度'}</h3><div class="progress" role="progressbar" aria-label="有效子任务完成率" ${valid.length?`aria-valuenow="${Math.round(done/valid.length*100)}"`:'aria-valuetext="暂无有效子任务"'}><span style="width:${valid.length?done/valid.length*100:0}%"></span></div><div class="pair"><span>已完成 / 有效子任务</span><strong>${done} / ${valid.length} · ${pct(done,valid.length)}</strong></div>${actions}</section>`;
  const list=`${sec(manage?'子任务':'我的子任务',`${tt.length} 项`)}<div class="list">${tt.length?tt.map(t=>taskRow(t,`${t.owner?'执行人 '+nameOf(t.owner):'无执行人'} · ${t.required?'必需':'选做'}`)).join(''):empty('暂无子任务',manage?'可添加子任务，直接指派或开放认领。':'已分派给你的子任务会显示在这里。')}</div>`;
  const claims=available.length?`${sec('开放认领')}<div class="list">${available.map(t=>taskRow(t,claimStateLabel[claimOf(t)?.status]||'可提交认领申请')).join('')}</div>`:'';
  return overview+progress+list+claims+(manage?logs(p.logs):'');
}
function claimReview(t){
  const claims=t.claims||[];
  const rows=claims.map(c=>`<div class="panel block"><h3>${E(personLabel(c.applicant))}</h3><p class="hint">${E(claimStateLabel[c.status])} · 申请于 ${stamp(c.requestedAt,true)}</p>${c.reason?`<p class="panel-note">${E(c.reason)}</p>`:''}${canDecideClaim(t,c)?`<div class="actions">${act('通过认领','form',`claimPass:${t.id}:${c.id}`,'primary')}${act('拒绝认领','form',`claimReject:${t.id}:${c.id}`)}</div>`:c.status==='pending'?'<p class="hint">请由有权指派该成员的管理员／教师处理。</p>':''}</div>`).join('');
  return `${sec('认领申请',`${claims.length} 条`)}${rows||empty('暂无认领申请','参与成员可以提交申请。')}`;
}
function taskDetail(t){
  if(!canTask(t))return empty('无权查看该任务','事项可能已分派给他人，或不在你的权限范围内。','info');
  const p=taskProject(t), manage=canManageWork(t.dept), editable=manage&&!taskLocked(t), own=t.owner===state.role&&!taskLocked(t);
  const crumb=p?`<div class="crumb">${link(`所属项目 · ${p.name}`,'project',p.id)}</div>`:'';
  if(!manage&&t.state==='unassigned'){
    const c=claimOf(t);
    return crumb+`<section class="panel details">${pill('开放认领','blue')}<h3>${E(t.name)}</h3><p>${E(t.goal)}</p>${kv([['交付要求',t.deliverable],['截止',stamp(t.due,true)]])}</section>${c?`<div class="msg block">${E(claimStateLabel[c.status])}。${c.reason?' '+E(c.reason):''}</div>`:`<div class="actions block">${act('申请认领','form',`claimApply:${t.id}`,'primary')}</div>`}`;
  }
  let actions='';
  if(own&&t.state==='todo')actions+=act('开始执行','startTask',t.id,'primary');
  if(own&&['doing','returned'].includes(t.state))actions+=act(t.state==='returned'?'重新提交':'提交成果','form',`submit:${t.id}`,'primary');
  if(editable&&t.state==='review')actions+=act('审核通过','form',`approve:${t.id}`,'primary')+act('退回修改','form',`return:${t.id}`);
  if(editable&&activeTask(t))actions+=act('延期','form',`extend:${t.id}`)+(t.owner&&assignableIds(t.dept,p).some(id=>id!==t.owner)?act('转派','form',`transfer:${t.id}`):'')+act('取消任务','form',`cancelTask:${t.id}`,'danger');
  if(canReopen(t))actions+=act('重开子任务','form',`reopen:${t.id}`);
  if(canWaive(t))actions+=act('调整为选做','form',`waive:${t.id}`);
  const history=manage?t.logs:t.logs.filter(row=>!['申请认领','通过认领','拒绝认领','关闭认领申请'].includes(row.label));
  return `${crumb}<section class="panel details">${pill(p?'子任务':'独立任务')} ${pill(...TASK_STATES[t.state])} ${overdue(t)?pill('当前逾期','amber'):lateDone(t)?pill('逾期完成','amber'):''}<h3>${E(t.name)}</h3><p>${E(t.goal)}</p>${kv([['交付要求',t.deliverable],['执行人',t.owner?nameOf(t.owner):'未分派'],['截止',stamp(t.due,true)],...(p?[['结项要求',t.required?'必需子任务':'选做子任务']]:[])])}</section>
    ${t.state==='returned'?`<div class="msg amber block"><b>退回原因</b><br>${E(t.returnReason)}</div>`:''}${p?.closed?'<div class="msg block">项目已结项，子任务仅供查看。</div>':''}${t.result?`<section class="panel block"><h3>最近提交</h3><p class="panel-note">${E(t.result)}</p></section>`:''}
    ${actions?`<div class="actions block">${actions}</div>`:''}${manage&&t.assignmentMode==='claim'?claimReview(t):''}${logs(history)}`;
}
function renderMeetings(){
  const manage=canManageMeetings(), scope=isTeacher(state.role)?'全部部门':deptOf(state.role);
  const visible=state.meetings.filter(canMeeting), live=visible.filter(m=>!m.canceled && m.end>NOW).sort((a,b)=>a.start.localeCompare(b.start)), history=visible.filter(m=>!live.includes(m)).sort((a,b)=>b.start.localeCompare(a.start));
  const row=(m)=>{const a=m.attendees[state.role];const [mLabel,tone]=meetingPhase(m);const pending=a && a.response==='invited' && !m.canceled && m.end>NOW;return item({title:m.name,source:`${m.dept} · ${m.type} · ${m.venue}`,meta:`${stamp(m.start)}–${m.end.slice(11,16)}`,tag:pending ? (m.revision?'改期待确认':'待回应') : mLabel,tone,icon:'calendar',type:'meeting',id:m.id});};
  return `<div class="group-page-head"><div><h3>会议预约</h3><p>${manage?`${E(scope)} · 组织与管理`:'我的会议邀请、签到和产出'}</p></div>${manage?act('发起预约','form','meetingNew','primary small','plus'):''}</div>${manage?link('会议统计','reviewStats','meetings'):''}${sec('进行中与即将开始',`${live.length} 场`)}<div class="list">${live.length?live.map(row).join(''):empty('暂无即将开始的会议','','calendar')}</div>${sec('历史与取消',`${history.length} 场`)}<div class="list">${history.length?history.map(row).join(''):empty('暂无历史会议','','calendar')}</div>`;
}
function meetingDetail(m){
  if(!canMeeting(m))return empty('无权查看该会议','只向受邀成员及授权管理者开放。','info');
  const [phase,tone]=meetingPhase(m), a=m.attendees[state.role], running=phase==='签到开放', ended=phase==='已结束', manage=canManageMeeting(m.dept);
  const total=rolledUp(m), att=a&&attendance(a), need=outputLabel(m);
  let actions='', admin='';
  if(a&&!m.canceled){
    if(!ended&&a.response==='invited')actions+=act('接受邀请','accept',m.id,'primary');
    if(m.start>NOW&&a.response!=='leave')actions+=act('登记请假','form',`leave:${m.id}`);
    if(running&&a.response==='accepted'&&!a.signed)actions+=act('现在签到','sign',m.id,'primary','checkCircle');
    if(ended&&['absent','rejected'].includes(att))actions+=act(att==='rejected'?'重新申请补签':'申请补签','form',`makeup:${m.id}`,'primary');
  }
  if(manage&&!m.canceled){
    if(m.start>NOW)admin+=act('改期','form',`reschedule:${m.id}`)+act('取消会议','form',`cancelMeeting:${m.id}`,'danger');
    if(ended&&!m.output)admin+=act(`提交${need}`,'form',`output:${m.id}`,'primary','file');
  }
  return `<section class="panel details">${pill(phase,tone)} ${pill(m.type,'gray')} ${m.revision&&!m.canceled?pill('已改期','amber'):''}<h3>${E(m.name)}</h3><p>${E(m.agenda)}</p>${kv([['时间',`${stamp(m.start,true)} — ${stamp(m.end,m.start.slice(0,10)!==m.end.slice(0,10))}`],['地点或链接',m.venue],['组织方',m.dept],['签到窗口','从会议开始到会议结束'],['会后要求',outputNeed[m.type]?`需提交${need}；纪要可选`:'纪要与行动项按需填写']])}</section>
    ${a?`<section class="panel block"><div class="panel-top"><h3>我的参会</h3>${pill(m.canceled?'邀请已撤回':!ended&&a.response==='invited'?'待回应':!ended&&m.start>NOW&&a.response==='accepted'?'已确认':ATTEND[att][0],m.canceled?'gray':ATTEND[att][1])}</div>${a.makeup?`<p class="panel-note">原始签到：未签到<br>补签申请：${E(a.makeup.reason)}${a.makeup.review?'<br>审批说明：'+E(a.makeup.review):''}</p>`:''}${actions?`<div class="actions">${actions}</div>`:''}</section>`:''}
    ${manage?`<section class="panel block"><div class="panel-top"><h3>出席与补签</h3>${!m.canceled?`<p>应到 ${total.expected} · 正常 ${total.normal} · 补签 ${total.makeup}</p>`:pill('不计入统计','gray')}</div>${Object.entries(m.attendees).map(([id,r])=>{const s=attendance(r);return `<div class="rowline"><span><b>${E(nameOf(id))}</b> ${pill(...ATTEND[s])}${r.makeup?`<br><small class="muted">${E(r.makeup.reason)}</small>`:''}</span>${s==='pending'&&!m.canceled?`<div class="actions">${act('通过','form',`makeupPass:${m.id}:${id}`,'primary small')}${act('退回','form',`makeupReturn:${m.id}:${id}`,'outline small')}</div>`:''}</div>`;}).join('')}${admin?`<div class="actions">${admin}</div>`:''}</section>`:''}
    ${m.output?`<section class="panel block"><div class="panel-top"><h3>${E(need)}</h3>${pill('已归档','teal')}</div><p class="panel-note">${E(m.output.content)}</p>${kv([['会议纪要',m.output.minutes||'未填写'],['会后行动',m.output.action||'未填写'],['归档时间',stamp(m.output.time)]])}</section>`:ended&&outputNeed[m.type]?`<div class="msg block">${E(need)}尚未归档。</div>`:''}${logs(manage?m.logs:m.logs.filter(e=>visibleMeetingEvent(e,state.role)))}`;
}
function visibleMeetingEvent(e,role){
  if(e.label==='补签通过'||e.label==='补签退回')return e.detail.startsWith(`${nameOf(role)}：`);
  if(['提交补签','会议签到','登记请假','接受会议邀请'].includes(e.label))return e.actor===role;
  return true;
}
function renderNotices(){
  return `<div class="msg">仅供知悉，不计入待办数量；需要操作的事项请回到「待办」。</div>${sec('知悉消息')}${visibleNotices().map(n=>`<section class="panel"><div class="panel-top"><h3>${E(n.title)}</h3><small class="muted">${stamp(n.time)}</small></div><p class="panel-note">${E(n.detail)}</p>${n.route&&canMeeting(meeting(n.route))?link('查看会议','meeting',n.route):''}</section>`).join('')}`;
}
function systemEntry(){
  const pending=mySystemAlerts().filter(n=>!n.read&&canOpenSystem(n)).length;
  return `<button type="button" class="icon-btn system-entry" data-act="system" aria-label="手机系统通知（模拟）${pending?`，${pending} 条未读`:''}" title="手机系统通知（模拟）">${uiIcon('phone')}${pending?'<span class="notice-dot"></span>':''}</button>`;
}
function renderSystemBanner(){
  const host=$('#system-banner');
  const latest=state.nav==='work'&&state.route?.type!=='system'?mySystemAlerts().find(n=>!n.read&&!n.hidden&&canOpenSystem(n)):null;
  host.hidden=!latest;
  if(!latest){host.innerHTML='';return;}
  const [title,body]=systemCopies[latest.kind];
  host.innerHTML=`<button class="system-banner-open" type="button" data-act="systemOpen" data-id="${latest.id}">${uiIcon('phone')}<span><small>IcePhone · 手机系统提醒（模拟）</small><strong>${title}</strong><span>${body}</span></span></button><button class="icon-btn" type="button" data-act="systemHide" data-id="${latest.id}" aria-label="收起系统提醒横幅">${uiIcon('close')}</button>`;
}
function renderSystemAlerts(){
  const n=mySystemAlerts();
  return `<p class="msg">这是手机系统通知的网页模拟，不会发送真实推送。此处不计入待办数量。</p>${sec('通知中心',`${n.length} 条`)}<div class="list">${n.length?n.map(alert=>{
    const [title,body]=systemCopies[alert.kind], available=canOpenSystem(alert), summary=available?(alert.read?'已查看 · ':'未查看 · ')+stamp(alert.time):'已失效 · 请以 App 中的最新安排为准';
    if(available)return item({title,source:body,meta:summary,tag:alert.read?'':'未读',icon:'bell',type:'systemOpen',id:alert.id});
    return `<article class="panel system-expired"><h3>${title}</h3><p class="hint">${E(summary)}</p></article>`;
  }).join(''):empty('暂无系统提醒','被加入项目、分派任务或邀请参会后，提醒会显示在这里。','bell')}</div>`;
}
function inPeriod(s){const d=s.slice(0,10);return state.statsFilter.period==='week'?d>='2026-12-14'&&d<='2026-12-20':state.statsFilter.period==='month'?d.startsWith('2026-12'):d.startsWith('2026-11');}
function scopedTasks(){return state.tasks.filter(t=>canManageWork(t.dept)&&t.dept===state.statsFilter.dept&&(state.statsFilter.project==='all'||(state.statsFilter.project==='standalone'?!t.project:t.project===state.statsFilter.project))&&t.state!=='canceled'&&inPeriod(t.due));}
function scopedMeetings(){
  const scope=isTeacher(state.role)?state.statsFilter.meetingDept:deptOf(state.role);
  return state.meetings.filter(m=>canManageMeeting(m.dept)&&(scope==='all'||m.dept===scope)&&!m.canceled&&inPeriod(m.start));
}
function metric(key,title,value){return `<button class="metric" type="button" data-act="metric" data-id="${key}" aria-pressed="${state.metric===key}"><strong>${E(value)}</strong><small>${E(title)}</small></button>`;}
const select=(opts,selected)=>opts.map(([v,l])=>`<option value="${E(v)}" ${v===selected?'selected':''}>${E(l)}</option>`).join('');
function statField(label,key,opts){return `<label>${E(label)}<select data-change="statFilter" data-id="${key}" data-focus="stat-${key}">${select(opts,state.statsFilter[key])}</select></label>`;}
function renderStats(){
  const isTask=state.stats==='tasks';
  if(isTask?!canCreateWork():!canManageMeetings())return empty('无权查看统计','','info');
  const meetingFilter=isTeacher(state.role)?statField('部门','meetingDept',[['all','全部部门'],...DEPARTMENTS.map(x=>[x,x])]):`<label>部门<select disabled>${select([[deptOf(state.role),deptOf(state.role)]],deptOf(state.role))}</select></label>`;
  const fields=`<div class="stats-fields">${(isTask?statField('归属','dept',(isTeacher(state.role)?PROJECT_SCOPES:[deptOf(state.role)]).map(x=>[x,x])):meetingFilter)}${statField('时间','period',[['month','2026 年 12 月'],['week','12 月 14 日 – 20 日'],['previous','2026 年 11 月']])}${isTask?statField('项目','project',[['all','全部任务'],['standalone','仅独立任务'],...state.projects.filter(p=>canManageWork(p.dept)&&p.dept===state.statsFilter.dept).map(p=>[p.id,p.name])]):''}</div>`;
  if(isTask){
    const list=scopedTasks(); const by={all:()=>true,unassigned:t=>t.state==='unassigned',todo:t=>t.state==='todo',doing:t=>['doing','returned'].includes(t.state),review:t=>t.state==='review',done:t=>t.state==='done',overdue,lateDone};
    const labels={all:'完成率（全部有效）',unassigned:'待分派',todo:'待执行',doing:'进行中（含退回）',review:'待审核',done:'已完成',overdue:'当前逾期',lateDone:'逾期完成'};
    const selected=state.metric in by?state.metric:'all';const subset=list.filter(by[selected]);
    return `${fields}<p class="hint">按任务截止日期统计 · 更新 ${stamp(NOW,true)}</p><div class="stats-metrics block">${Object.entries(labels).map(([k,l])=>metric(k,l,k==='all'?pct(list.filter(by.done).length,list.length):list.filter(by[k]).length)).join('')}</div><details class="explain"><summary>统计口径</summary><p>完成率＝已完成 ÷ 当前筛选范围内的有效任务；取消项排除，零分母显示「—」。逾期是独立标记，可与流程状态重叠；当前未完成的逾期与逾期完成分开。</p></details>${sec(selected==='all'?'全部有效任务':`${labels[selected]} · 明细`,`${subset.length} 项`)}<div class="list">${subset.length?subset.map(t=>item({title:t.name,source:`${taskScope(t)} · ${nameOf(t.owner)}`,meta:`截止 ${stamp(t.due)}${lateDone(t)?' · 逾期完成':overdue(t)?' · 当前逾期':''}`,tag:TASK_STATES[t.state][0],tone:TASK_STATES[t.state][1],type:'task',id:t.id})).join(''):empty('当前筛选无任务','可切换项目或时间。')}</div>`;
  }
  const list=scopedMeetings();const ended=list.filter(m=>m.end<=NOW);const totals=ended.map(rolledUp).reduce((x,y)=>({expected:x.expected+y.expected,normal:x.normal+y.normal,makeup:x.makeup+y.makeup}),{expected:0,normal:0,makeup:0});
  const withOutput=ended.filter(m=>m.output), required=ended.filter(m=>outputNeed[m.type]);
  const sets={all:list,attendance:ended,expected:ended,normal:ended.filter(m=>rolledUp(m).normal>0),makeup:ended.filter(m=>rolledUp(m).makeup>0),output:required};
  const qs={all:['会议场次',list.length],attendance:['出席率 · 含补签',pct(totals.normal+totals.makeup,totals.expected)],expected:['应到人次',totals.expected],normal:['正常签到人次',totals.normal],makeup:['补签通过人次',totals.makeup],output:['必需产出已归档 / 应交',`${required.filter(m=>m.output).length}/${required.length}`]};
  const subset=sets[state.metric]||list;
  return `${fields}<p class="hint">按会议开始日期统计 · 更新 ${stamp(NOW,true)}</p><div class="stats-metrics block">${Object.entries(qs).map(([k,[l,v]])=>metric(k,l,v)).join('')}</div><details class="explain"><summary>出席率与产出口径</summary><p>出席率＝（正常签到＋批准补签）÷ 应到人次。会议场次可含未结束会议；出席与产出仅统计已结束的非取消会议。会前登记请假不计入应到，未响应的受邀成员仍计入；会后冻结名单，不覆盖原签到。必需产出由会议类型决定。</p></details><section class="panel"><div class="panel-top"><h3>已归档产出 · ${withOutput.length} 份</h3>${withOutput.length?act('演示导出','export','','outline small','download'):''}</div><p class="panel-note">按所选部门和时间汇总，点击下方会议查看产出。实际导出权限由后台单独校验。</p></section>${sec(state.metric==='all'?'会议明细':(qs[state.metric]?.[0]||'会议')+' · 明细',`${subset.length} 场`)}<div class="list">${subset.length?subset.map(m=>item({title:m.name,source:`${m.dept} · ${m.type} · ${stamp(m.start)}`,meta:m.output?'产出已归档':outputNeed[m.type]?'需要会后产出':'产出可选',tag:meetingPhase(m)[0],tone:meetingPhase(m)[1],icon:'calendar',type:'meeting',id:m.id})).join(''):empty('当前筛选无会议','可切换时间或统计项。')}</div>`;
}
function toast(text){clearTimeout(toastTimer);$('#toast').textContent=text;toastTimer=setTimeout(()=>$('#toast').textContent='',2700);}
function go(type,id){
  if((type==='timetable'&&!canUseTimetable(state.role))||(type==='availability'&&!availabilityScopes().length))return;
  const previous=state.route, duplicate=previous?.type===type&&previous.id===id;
  if(!duplicate)state.route={type,id,prev:previous?.prev?.type===type&&previous.prev.id===id?previous.prev.prev:previous};
}
function showRole(role){
  state.role=role;state.route=null;state.todoTab='current';
  state.statsFilter.dept=deptOf(role)||TASK_DEPT;state.statsFilter.project='all';state.statsFilter.meetingDept='all';state.stats='tasks';state.metric='all';
}
function jumpModule(id){state.nav='work';state.module=id;state.route=null;}
function startScene(id){
  const setting={claim:['member','tasks','task','t8'],exceptions:['lead','tasks','project','p2'],task:['member','tasks','task','t1'],meeting:['lead','meetings','meeting','m1'],makeup:['member','meetings','meeting','m3']}[id];
  if(setting){showRole(setting[0]);jumpModule(setting[1]);go(setting[2],setting[3]);}
}
const field=(label,key,value='',type='text',req=true,help='',max=100)=>`<label class="field">${E(label)}<input name="${key}" type="${type}" ${type==='text'?`maxlength="${max}"`:''} ${req?'required':''} value="${E(value)}">${help?`<span class="field-help">${E(help)}</span>`:''}</label>`;
const area=(label,key,value='',req=true)=>`<label class="field">${E(label)}<textarea name="${key}" maxlength="1500" ${req?'required':''}>${E(value)}</textarea></label>`;
const optField=(label,key,opts,chosen='')=>`<label class="field">${E(label)}<select name="${key}" required>${select(opts,chosen)}</select></label>`;
const checks=(label,key,opts)=>`<fieldset class="field"><legend>${E(label)}</legend>${opts.map(([id,label,checked])=>`<label class="check"><input type="checkbox" name="${key}" value="${E(id)}" ${checked?'checked':''}>${E(label)}</label>`).join('')}</fieldset>`;
const requiredCheck=`<label class="field check"><input type="checkbox" name="required" checked>必需子任务（未完成时无法结项）</label>`;
const reason=()=>area('原因（必填）','reason');
const note=(text)=>`<div class="msg">${E(text)}</div>`;
const fallbackDate=(s)=>s>NOW?s:date(18,'18:00');
function readText(d,key,required=true,limit=key==='name'||key==='venue'?100:1500){
  const text=String(d.get(key)||'').replace(/\r\n?/g,'\n').trim();
  check(!required||text,'请填写必填内容，不能只输入空格。');
  check(text.length<=limit,`内容最多 ${limit} 个字符。`);
  check(!/[\u0000-\u0008\u000B-\u001F\u007F]/.test(text),'内容含不可显示的控制字符。');
  if(key==='name'||key==='venue')check(!/[\n\t]/.test(text),'此字段只允许单行文字。');
  return text;
}
const getText=(d,key)=>readText(d,key);
function future(d,key){
  const s=getText(d,key), parsed=new Date(`${s}:00Z`);
  check(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(s)&&!Number.isNaN(parsed.getTime())&&parsed.toISOString().slice(0,16)===s,'请输入有效的日期和时间。');
  check(s>NOW,'时间必须晚于演示时间 2026-12-18 14:00。');return s;
}
function ownerField(ids,selected=''){
  return optField('执行人（限选 1 人）','owner',[['','请选择执行人'],...ids.map(id=>[id,personLabel(id)])],selected);
}
function readMembers(d,key,allowed=MEMBER_IDS){
  const ids=d.getAll(key);
  check(ids.length>0,key==='member'?'至少选择一位项目参与成员。':'至少选择一位参会成员。');
  check(new Set(ids).size===ids.length&&ids.every(id=>allowed.includes(id)),'成员选择无效，请重新选择。');
  return ids;
}
function readOwner(d,ids){
  const values=d.getAll('owner');
  check(values.length===1&&ids.includes(values[0]),'请选择一位有资格的执行人。');
  return values[0];
}
function modal(title,content,primary,onSubmit,kind='primary'){
  lastTrigger=document.activeElement;
  sheet.innerHTML=`<form id="dialog-form"><h2 id="modal-title">${E(title)}</h2><div class="forms">${content}<div class="form-error" role="alert"></div></div><div class="form-foot">${act('返回','dismiss')}${primary?`<button type="submit" class="${kind}">${E(primary)}</button>`:''}</div></form>`;
  submitForm=onSubmit;sheet.showModal();
}
function rolePicker(){
  lastTrigger=document.activeElement;
  sheet.innerHTML=`<h2 id="modal-title">切换演示身份</h2><p class="hint block">仍有查看权限时会留在当前详情，演示数据不会重置。</p><div class="role-modal">${Object.entries(DEMO_ROLES).map(([id,label])=>`<button class="item" data-act="role" data-id="${id}" aria-pressed="${state.role===id}"><span class="avatar ${id}">${nameOf(id)[0]}</span><span><b>${label}</b><small>${E(personLabel(id))}</small></span>${I('chev')}</button>`).join('')}</div><div class="form-foot">${act('返回','dismiss')}</div>`;
  submitForm=null;sheet.showModal();
}
function formBasics(label,due){return field(`${label}名称`,'name')+area('目标','goal')+area('交付要求','deliverable')+field('截止时间','due',due,'datetime-local');}
function readBasics(d){return {name:getText(d,'name'),goal:getText(d,'goal'),deliverable:getText(d,'deliverable'),due:future(d,'due')};}
function workScopeField(label,scopes){
  return isTeacher(state.role)?optField(label,'scope',[['','请选择归属'],...scopes.map(x=>[x,x])]):note(`${label}：${deptOf(state.role)}`);
}
function readScope(d,scopes){
  const scope=isTeacher(state.role)?d.get('scope'):deptOf(state.role);
  check(scopes.includes(scope)&&canManageWork(scope),'请选择可管理的归属。');return scope;
}
const ownerInput=(ids,p)=>`<div data-owner-options>${ownerField(ids)}${p&&isTeacher(state.role)?'<p class="hint" data-join-hint hidden>该成员将同时加入项目并收到项目提醒。</p>':''}</div>`;
function syncAssignmentFields(form){
  const owner=form.elements.namedItem('owner');if(!owner)return;
  const claim=form.elements.namedItem('assignmentMode')?.value==='claim';
  const box=form.querySelector('[data-owner-options]');
  if(box)box.hidden=claim;
  owner.disabled=claim;owner.required=!claim;
  if(claim)owner.value='';
  const hint=form.querySelector('[data-join-hint]');
  if(hint)hint.hidden=!owner.value||inProject(project(form.dataset.project),owner.value);
  if(form.elements.namedItem('assignmentMode'))form.querySelector('[type="submit"]').textContent=claim?'发布认领':'创建并分派';
}
function createTaskForm(p){
  const label=p?'子任务':'任务', ids=assignableIds(p?.dept||deptOf(state.role),p);
  const options=p?optField('分派方式','assignmentMode',[['direct','直接指派'],['claim','开放认领']],'direct'):workScopeField('任务归属',DEPARTMENTS);
  modal(`新建${label}`, (p?note(`所属项目：${p.name}。仅项目参与成员可申请认领。`):note('这是独立任务，须直接指派 1 人。'))+formBasics(label,p?fallbackDate(p.due):date(24))+options+ownerInput(ids,p)+(p?requiredCheck:''),'创建并分派',d=>{
    const scope=p?p.dept:readScope(d,DEPARTMENTS);
    check(canManageWork(scope)&&(!p||!p.closed),'无权在此创建任务。');
    const data=readBasics(d), assignmentMode=p?d.get('assignmentMode'):'direct';
    check(['direct','claim'].includes(assignmentMode),'请选择有效的分派方式。');
    if(assignmentMode==='claim')check(!d.getAll('owner').length,'开放认领不能预先指派。');
    const owner=assignmentMode==='direct'?readOwner(d,assignableIds(scope,p)):null;
    if(owner)addAssigneeToProject(p,owner);
    const t={id:`t${++state.seq}`,project:p?.id||null,dept:scope,...data,owner,required:!!p&&d.has('required'),assignmentMode,claims:[],state:owner?'todo':'unassigned',result:null,doneAt:null,logs:[]};
    log(t,owner?`分派给${nameOf(owner)}`:'开放认领');state.tasks.push(t);
    if(owner)queueSystem('task',t,[owner]);
    if(!p)jumpModule('tasks');go('task',t.id);
    return owner?`已分派给${nameOf(owner)}，演示待办和系统提醒已生成。`:'子任务已开放认领，尚无执行人。';
  });
  if(p)sheet.querySelector('form').dataset.project=p.id;
}
function projectForm(mode,p){
  if(mode==='projectNew'){
    check(canCreateWork(),'无权新建项目。');
    const ids=assignableIds(deptOf(state.role));
    return modal('新建项目',workScopeField('项目归属',PROJECT_SCOPES)+formBasics('项目',date(24))+checks('项目参与成员（至少 1 人）','member',ids.map(id=>[id,personLabel(id)])),'创建项目',d=>{
      const dept=readScope(d,PROJECT_SCOPES),data=readBasics(d),members=readMembers(d,'member',assignableIds(dept));
      const rec={id:`p${++state.seq}`,dept,...data,members,closed:false,logs:[]};
      log(rec,'发起项目',`归属：${dept}；参与成员：${members.map(nameOf).join('、')}`);state.projects.push(rec);queueSystem('project',rec,members);
      jumpModule('tasks');go('project',rec.id);return '项目已创建，参与成员收到演示系统提醒。';
    });
  }
  if(mode==='standaloneNew'){check(canCreateWork(),'无权新建任务。');return createTaskForm();}
  check(p&&canManageWork(p.dept)&&!p.closed,'无权修改该项目。');
  if(mode==='taskNew')return createTaskForm(p);
  if(mode==='close')return modal('确认项目结项',note('所有必需子任务必须完成。结项会取消未完成的选做任务并关闭它们的认领申请。'),'确认结项',()=>{
    const tt=projectTasks(p.id);
    check(canManageWork(p.dept)&&!p.closed&&tt.some(t=>t.state!=='canceled')&&tt.every(t=>!t.required||t.state==='done'),'项目尚不满足结项条件。');
    tt.filter(t=>!t.required&&activeTask(t)).forEach(t=>cancelWork(t,'项目结项时取消未完成的选做任务。','随项目结项取消'));
    p.closed=true;log(p,'确认项目结项');return '项目已结项。';
  });
}
function cancelWork(t,why,historyTag){
  const oldState=t.state;
  t.state='canceled';withdrawSystems('task',t.id);closeClaims(t,'任务已取消，不再开放认领。');
  log(t,'取消任务',`${TASK_STATES[oldState][0]} → 已取消；${why}`);handled('task',t,historyTag,t.owner);
  if(oldState==='review')for(const role of workManagers(t.dept))handled('task',t,'审核撤回',role);
}
function taskForm(mode,t,who){
  check(canTask(t)&&!taskLocked(t),'无权修改该任务。');
  if(mode==='claimApply'){
    check(openClaim(t)&&!claimOf(t),'当前无法提交认领。');
    return modal('申请认领',note('通过审批后才会成为唯一执行人。'),'提交申请',()=>{requestClaim(t);return '认领申请已提交，等待审批。';});
  }
  if(mode==='claimPass'||mode==='claimReject'){
    const c=(t.claims||[]).find(a=>a.id===who),pass=mode==='claimPass';
    check(canDecideClaim(t,c),'该子任务已分派或该申请不可审批。');
    return modal(pass?'通过认领':'拒绝认领',pass?note(`确认将任务唯一指派给${nameOf(c.applicant)}？其他待审申请将关闭。`):reason(),pass?'确认通过':'确认拒绝',d=>{
      decideClaim(t,c,pass,pass?'':getText(d,'reason'));return pass?'认领通过，已生成待办和演示系统提醒。':'已拒绝，申请人会收到知悉消息。';
    });
  }
  if(mode==='reopen'||mode==='waive'){
    const reopen=mode==='reopen';check(reopen?canReopen(t):canWaive(t),'当前任务不可调整。');
    return modal(reopen?'重开子任务':'调整为选做',note(reopen?'任务回到待执行，执行人不变；原成果与完成记录留在历史。':'任务仍保持已取消，不计入完成率；本条不再阻止项目结项。')+reason(),reopen?'确认重开':'确认调整',d=>{
      const why=getText(d,'reason');if(reopen)reopenTask(t,why);else waiveRequired(t,why);return '已保存变更和操作原因。';
    });
  }
  if(mode==='submit'){
    const canSubmit=()=>t.owner===state.role&&!taskLocked(t)&&['doing','returned'].includes(t.state);
    check(canSubmit(),'仅执行人可提交可执行的任务。');
    const resub=t.state==='returned';
    return modal(resub?'重新提交成果':'提交成果',area('成果说明或资料链接','result',t.result||''),'提交审核',d=>{
      check(canSubmit(),'任务状态已改变，请刷新后再试。');
      t.result=getText(d,'result');t.state='review';log(t,resub?'重新提交成果':'提交成果',t.result);handled('task',t,'已提交审核');return '已提交，授权管理者收到审核待办。';
    });
  }
  const editable=()=>canManageWork(t.dept)&&!taskLocked(t)&&activeTask(t);
  check(editable(),'仅授权管理者可调整未完成的任务。');
  if(mode==='approve'||mode==='return'){
    const reviewable=()=>editable()&&t.state==='review';
    check(reviewable(),'任务不在待审核状态。');
    if(mode==='approve')return modal('审核通过',note('确认成果符合交付要求后，任务将标记为已完成。')+area('审核说明（选填）','reason','',false),'确认通过',d=>{
      check(reviewable(),'任务状态已改变，请刷新后再试。');
      const review=readText(d,'reason',false);t.state='done';t.doneAt=NOW;log(t,'审核通过',review);handled('task',t,'已审核通过');return '审核通过，任务已完成。';
    });
    return modal('退回成果',reason(),'确认退回',d=>{
      check(reviewable(),'任务状态已改变，请刷新后再试。');
      t.returnReason=getText(d,'reason');t.state='returned';log(t,'退回成果',t.returnReason);handled('task',t,'已退回');return '已退回，执行人收到重提待办。';
    });
  }
  if(mode==='extend')return modal('延长截止时间',field('新的截止时间','due',fallbackDate(t.due),'datetime-local')+reason(),'确认延期',d=>{
    check(editable(),'任务状态已改变，请刷新后再试。');
    const due=future(d,'due');check(due>t.due,'新截止时间须晚于原截止时间。');const why=getText(d,'reason');log(t,'延期',`${stamp(t.due)} → ${stamp(due)}；${why}`);t.due=due;return '截止时间和待办已更新。';
  });
  if(mode==='transfer'){
    const p=taskProject(t),label=p?'子任务':'任务',candidates=()=>assignableIds(t.dept,p).filter(id=>id!==t.owner);
    check(t.owner&&candidates().length,'没有可转派的执行人。');
    modal(`转派${label}`,ownerInput(candidates(),p)+reason(),'确认转派',d=>{
      check(editable()&&t.owner,'任务状态已改变，请刷新后再试。');
      const prev=t.owner,oldState=t.state,next=readOwner(d,candidates()),why=getText(d,'reason');
      addAssigneeToProject(p,next);
      log(t,`转派${label}`,`${nameOf(prev)} → ${nameOf(next)}；${why}`);
      Object.assign(t,{owner:next,state:'todo',result:null,returnReason:null});withdrawSystems('task',t.id);queueSystem('task',t,[next]);
      handled('task',t,'已转派',prev);if(oldState==='review')for(const role of workManagers(t.dept))handled('task',t,'审核撤回',role);
      return '原待办已撤回，新执行人收到分派和演示系统提醒。';
    });
    if(p)sheet.querySelector('form').dataset.project=p.id;
    return;
  }
  if(mode==='cancelTask')return modal(t.project?'取消子任务':'取消任务',note(t.required?'取消必需子任务后，必须另行调整为选做，才不会阻止项目结项。':'取消后不再计入有效任务，也会关闭未审批的认领。')+reason(),'确认取消',d=>{
    check(editable(),'任务状态已改变，请刷新后再试。');cancelWork(t,getText(d,'reason'),'已取消');return '任务已取消，待办已撤回。';
  },'danger');
}
function meetingForm(mode,m,who){
  if(mode==='meetingNew'){
    check(canManageMeetings(),'仅部门负责人或管理员／教师可发起预约。');
    const deptField=isTeacher(state.role)?optField('会议归属部门','meetingDept',[['','请选择部门'],...meetingDepartments().map(x=>[x,x])]):note(`会议归属部门：${deptOf(state.role)}`);
    const inviteOptions=meetingInviteIds().map(id=>[id,personLabel(id)]);
    return modal('发起会议预约',deptField+field('会议名称','name')+optField('会议类型','type',Object.keys(outputNeed).map(k=>[k,k]),'组会')+field('开始时间','start',date(22,'16:00'),'datetime-local')+field('结束时间','end',date(22,'17:00'),'datetime-local')+field('地点或线上链接','venue')+checks('邀请成员（至少一人）','invite',inviteOptions)+area('议题','agenda'),'发送邀请',d=>{
      const dept=isTeacher(state.role)?d.get('meetingDept'):deptOf(state.role);
      check(canManageMeeting(dept),'请选择可管理的会议归属部门。');
      const start=future(d,'start'),end=future(d,'end'),invite=readMembers(d,'invite',meetingInviteIds()),type=getText(d,'type');
      check(end>start,'结束时间必须晚于开始时间。');
      check(Object.hasOwn(outputNeed,type),'请选择有效的会议类型。');
      const name=getText(d,'name'),venue=getText(d,'venue'),agenda=getText(d,'agenda');
      const item={id:`m${++state.seq}`,name,type,dept,venue,agenda,start,end,attendees:roster(invite.map(id=>[id,'invited'])),canceled:false,revision:0,logs:[],output:null};
      log(item,'发出会议邀请',`${invite.length} 位受邀成员`);state.meetings.push(item);queueSystem('meeting',item,invite);jumpModule('meetings');go('meeting',item.id);return '会议已预约，受邀成员收到待办及演示系统提醒。';
    });
  }
  check(canMeeting(m)&&!m.canceled,'该会议不可操作。');
  const a=m.attendees[state.role], manage=canManageMeeting(m.dept);
  if(mode==='leave'){
    check(a&&m.start>NOW&&a.response!=='leave','签到窗口开放后不能登记请假。');
    return modal('登记请假',note('会前登记请假后，将不计入应到人次。')+reason(),'确认请假',d=>{
      const why=getText(d,'reason');a.response='leave';log(m,'登记请假',why);handled('meeting',m,'已登记请假');return '已登记请假，邀请不再需要处理。';
    });
  }
  if(mode==='makeup'){
    check(a&&m.end<=NOW&&['absent','rejected'].includes(attendance(a)),'当前不可申请补签。');
    return modal('申请补签',note('原始签到记录不会改变。审批通过后，会另记为「已补签」。')+reason(),'提交申请',d=>{
      a.makeup={state:'pending',reason:getText(d,'reason'),requested:NOW,review:''};log(m,'提交补签',`${nameOf(state.role)}：${a.makeup.reason}`);handled('meeting',m,'已申请补签');return '申请已提交，授权管理者收到审批待办。';
    });
  }
  check(manage,'仅授权管理者能够管理会议。');
  if(mode==='makeupPass'||mode==='makeupReturn'){
    const rec=m.attendees[who]?.makeup, pass=mode==='makeupPass';check(m.end<=NOW&&rec?.state==='pending','补签申请不在待审状态。');
    return modal(pass?'通过补签申请':'退回补签申请',note(`${nameOf(who)}的原始签到：未签到。`)+(pass?area('审批说明（选填）','reason','',false):reason()),pass?'确认通过':'确认退回',d=>{
      const review=pass?readText(d,'reason',false):getText(d,'reason');Object.assign(rec,{state:pass?'makeup':'rejected',review});
      log(m,pass?'补签通过':'补签退回',`${nameOf(who)}：${review||'确认出席'}`);handled('meeting',m,pass?'补签已通过':'补签已退回');
      notice(who,pass?'补签已通过':'补签申请已退回',`${m.name}：${review||'已记为补签出席。'}`,m.id);return pass?'已计入补签出席，原始记录保留。':'已退回补签申请。';
    });
  }
  if(mode==='output'){
    check(m.end<=NOW&&!m.output,'仅结束且未归档的会议可提交产出。');const need=outputLabel(m);
    return modal(`提交${need}`,area(`${need}正文`, 'content','',!!outputNeed[m.type])+area('会议纪要（选填）','minutes','',false)+area('会后行动项（选填）','action','',false),'提交并归档',d=>{
      const content=readText(d,'content',false),minutes=readText(d,'minutes',false),action=readText(d,'action',false);
      check(outputNeed[m.type]?content:content||minutes||action,'至少填写一项产出；必需产出需填写正文。');
      m.output={content,minutes,action,time:NOW};log(m,`提交并归档${need}`);if(outputNeed[m.type])handled('meeting',m,`${need}已归档`);return '已归档，可在会议详情和统计中查看。';
    });
  }
  check(m.start>NOW,'会议已开始，不能改期或取消。');
  if(mode==='reschedule')return modal('改期会议',field('新的开始时间','start',m.start,'datetime-local')+field('新的结束时间','end',m.end,'datetime-local')+reason()+note('原确认需要重新确认；最新待办会替换旧安排，不生成重复邀请。'),'发送改期',d=>{
    const start=future(d,'start'),end=future(d,'end');check(end>start,'结束时间必须晚于开始时间。');check(start!==m.start||end!==m.end,'请修改会议时间。');const why=getText(d,'reason');
    log(m,'会议改期',`${stamp(m.start)} → ${stamp(start)}；${why}`);Object.assign(m,{start,end,revision:m.revision+1});
    for(const [id,r] of Object.entries(m.attendees))if(r.response!=='leave')r.response='invited';else notice(id,'已请假的会议改期',`${m.name}改至 ${stamp(start,true)}；已登记的请假不受影响。`,m.id);
    withdrawSystems('meeting',m.id);queueSystem('reschedule',m,Object.keys(m.attendees).filter(id=>m.attendees[id].response==='invited'));
    return '会议已改期，待办只保留最新安排。';
  });
  if(mode==='cancelMeeting')return modal('取消会议',note('所有邀请将撤回，受邀人收到知悉消息；此会议不计入统计。')+reason(),'确认取消',d=>{
    const why=getText(d,'reason');m.canceled=true;withdrawSystems('meeting',m.id);log(m,'取消会议',why);
    for(const [id,r] of Object.entries(m.attendees)){if(r.response==='invited')handled('meeting',m,'邀请已撤回',id);notice(id,'会议已取消',`${m.name}已取消。原因：${why}`,m.id);}
    return '会议已取消，邀请待办已撤回。';
  },'danger');
}
const formGroups={projectNew:'project',standaloneNew:'project',taskNew:'project',close:'project',submit:'task',approve:'task',return:'task',extend:'task',transfer:'task',cancelTask:'task',claimApply:'task',claimPass:'task',claimReject:'task',reopen:'task',waive:'task',meetingNew:'meeting',leave:'meeting',makeup:'meeting',makeupPass:'meeting',makeupReturn:'meeting',output:'meeting',reschedule:'meeting',cancelMeeting:'meeting'};
function showForm(id){const [mode,key,who]=id.split(':');const group=formGroups[mode];if(group==='project')return projectForm(mode,project(key));if(group==='task')return taskForm(mode,task(key),who);if(group==='meeting')return meetingForm(mode,meeting(key),who);}
function csvSafe(s){const value=String(s??'');return '"'+(/^[\s]*[=+@\-\t\r]/.test(value)?"'"+value:value).replaceAll('"','""')+'"';}
function exportOutputs(){
  check(state.nav==='reviewStats'&&state.stats==='meetings'&&canManageMeetings(),'没有演示导出权限。');
  const rows=[['部门','会议','开始时间','产出类型','产出正文','纪要','会后行动','归档时间'],...scopedMeetings().filter(m=>m.end<=NOW&&m.output).map(m=>[m.dept,m.name,stamp(m.start,true),outputLabel(m),m.output.content,m.output.minutes,m.output.action,stamp(m.output.time,true)])];
  check(rows.length>1,'当前筛选没有可导出的产出。');const url=URL.createObjectURL(new Blob(['\ufeff'+rows.map(row=>row.map(csvSafe).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}));
  const a=document.createElement('a');a.href=url;a.download='WeRun-会议产出-演示.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),6000);toast('已生成演示 CSV。');
}
sheet.addEventListener('close',()=>{sheet.classList.remove('fl-dialog','fl-bottom','fl-dark','fl-chat-settings','fl-publish-dialog','fl-photo-dialog');submitForm=null;if(lastTrigger?.isConnected)lastTrigger.focus();lastTrigger=null;});
sheet.addEventListener('submit',async e=>{
  e.preventDefault();
  const form=e.target, onSubmit=submitForm;
  if(!onSubmit||form.getAttribute('aria-busy')==='true')return;
  const isActive=()=>sheet.open&&form.isConnected&&submitForm===onSubmit;
  const button=form.querySelector('button[type="submit"]');
  form.setAttribute('aria-busy','true');
  if(button)button.disabled=true;
  try{
    const result=onSubmit(new FormData(form),isActive);
    const msg=result instanceof Promise?await result:result;
    if(isActive()){sheet.close();render();screen.focus({preventScroll:true});toast(msg);}
  }catch(err){if(isActive())form.querySelector('.form-error').textContent=err.message;}
  finally{form.removeAttribute('aria-busy');if(button)button.disabled=false;}
});
document.addEventListener('change',e=>{
  const el=e.target;
  if(el.dataset.change==='availability'&&state.route?.type==='availability'){
    const scopes=availabilityScopes(), key=el.dataset.id, value=key==='week'?Number(el.value):el.value;
    if(scopes.length&&((key==='scope'&&scopes.includes(value))||(key==='year'&&Timetable.years.includes(value))
      ||(key==='week'&&Number.isInteger(value)&&value>=1&&value<=Timetable.weekCount))){
      state.availability[key]=value;render(true);
    }
    return;
  }
  const canChangeCourse=state.route?.type==='timetable'&&canUseTimetable(state.role);
  if(canChangeCourse&&el.dataset.change==='courseYear'&&Timetable.years.includes(el.value)){state.timetable.year=el.value;render(true);}
  if(canChangeCourse&&el.dataset.change==='courseWeek'){
    const week=Number(el.value);
    if(Number.isInteger(week)&&week>=1&&week<=Timetable.weekCount){state.timetable.week=week;render(true);}
  }
  if(el.dataset.change==='order'){state.order=el.value;render(true);}
  if(el.dataset.change==='statFilter'){state.statsFilter[el.dataset.id]=el.value;if(el.dataset.id==='dept')state.statsFilter.project='all';state.metric='all';render(true);}
  if(el.form?.id==='dialog-form'&&['assignmentMode','owner'].includes(el.name))syncAssignmentFields(el.form);
});
document.addEventListener('click',e=>{
  const hit=e.target.closest('[data-act]');if(!hit)return;
  const {act:action,id=''}=hit.dataset;
  try{
    let focus=true;
    if(action.startsWith('ui-')){uiMore(action,id,hit);return;}
    if(action==='form'){showForm(id);return;}
    if(action.startsWith('course')&&(!canUseTimetable(state.role)||state.route?.type!=='timetable'))return;
    if(action==='courseNew'){openTimetableAdd(id);return;}
    if(action==='courseDetail'){openTimetableDetail(id);return;}
    if(action==='courseImport'){openTimetableImport();return;}
    if(action==='rolePicker'){rolePicker();return;}
    if(action==='dismiss'){sheet.close();return;}
    if(action==='reset'){modal('重置原型演示',note('将恢复初始事项并清空本轮演示操作。'),'确认重置',()=>{state=seed();resetReplica();return '已恢复初始演示。';});return;}
    if(action==='export'){exportOutputs();return;}
    if(action==='scene')startScene(id);
    else if(action==='role'){
      if(sheet.open)sheet.close();
      const route=state.route;showRole(id);ui.query='';
      if(uiAuth())state.nav='messages';
      if(route?.type==='availability'&&availabilityScopes().length||route?.type==='timetable'&&canUseTimetable(state.role)||route?.type==='task'&&canTask(task(route.id))||route?.type==='project'&&canProject(project(route.id))||route?.type==='meeting'&&canMeeting(meeting(route.id)))state.route={type:route.type,id:route.id,prev:null};
      toast(`已切换为${DEMO_ROLES[id]} · ${nameOf(id)}`);
    }
    else if(action==='reviewStats'){
      if(id==='meetings'&&!canManageMeetings())return;
      if(sheet.open)sheet.close();
      if(!canCreateWork())showRole('lead');
      state.route=null;state.nav='reviewStats';state.stats=id==='meetings'?'meetings':'tasks';state.metric='all';
    }
    else if(action==='nav'){if(!isNavVisible(id))return;state.nav=id;state.route=null;state.metric='all';}
    else if(action==='module')jumpModule(id);
    else if(action==='system'){go('system','');}
    else if(action==='systemOpen'){
      const alert=mySystemAlerts().find(n=>n.id===id);check(canOpenSystem(alert),'此提醒已失效，请以 App 最新安排为准。');
      alert.read=true;alert.hidden=true;state.module=alert.type==='meeting'?'meetings':'tasks';go(alert.type,alert.target);
    }
    else if(action==='systemHide'){const alert=mySystemAlerts().find(n=>n.id===id);if(alert)alert.hidden=true;}
    else if(action==='timetable'||action==='availability')go(action,'');
    else if(action==='courseWeek'){
      if(!['-1','1'].includes(id))return;
      state.timetable.week=Math.max(1,Math.min(Timetable.weekCount,state.timetable.week+Number(id)));
      render(true);
      const next=screen.querySelector(`[data-act="courseWeek"][data-id="${id}"]`);
      if(next?.disabled)screen.querySelector('[data-focus="course-week"]')?.focus();else next?.focus();
      return;
    }
    else if(action==='todoTab'){state.todoTab=id;if(id==='done')state.order='recent';focus=false;}
    else if(action==='stats'){if(id==='meetings'&&!canManageMeetings())return;state.stats=id;state.metric='all';}
    else if(action==='metric'){state.metric=id;focus=false;}
    else if(action==='back'){if(!state.route&&state.nav==='reviewStats'){state.nav='work';state.module=state.stats==='meetings'?'meetings':'tasks';}else state.route=state.route?.prev||null;}
    else if(action==='notices'){for(const n of visibleNotices()){const key=`${state.role}:${n.id}`;if(!state.noticesRead.includes(key))state.noticesRead.push(key);}go('notices','');}
    else if(['task','project','meeting'].includes(action))go(action,id);
    else if(action==='startTask'){
      const t=task(id);check(t?.owner===state.role&&t.state==='todo'&&!taskLocked(t),'该任务不能开始执行。');t.state='doing';log(t,'开始执行');handled('task',t,'已开始执行');toast(todos().some(r=>r.id===id)?'已开始执行，到期提醒仍会显示。':'已开始执行。');
    }
    else if(action==='accept'){
      const m=meeting(id), a=m?.attendees[state.role];check(a?.response==='invited'&&!m.canceled&&m.end>NOW,'此邀请已不可回应。');a.response='accepted';log(m,'接受会议邀请');handled('meeting',m,'已接受邀请');toast('已接受。签到窗口开放后可签到。');
    }
    else if(action==='sign'){
      const m=meeting(id), a=m?.attendees[state.role];check(a?.response==='accepted'&&!a.signed&&!m.canceled&&m.start<=NOW&&m.end>NOW,'当前不在可签到状态。');a.signed=true;log(m,'会议签到');handled('meeting',m,'已签到');toast('签到成功。');
    }else return;
    render(!focus);
    if(focus)screen.focus({preventScroll:true});
    else screen.querySelector(`[data-act="${action}"][data-id="${id}"]`)?.focus({preventScroll:true});
  }catch(err){toast(err.message);}
});
const previewView=new URLSearchParams(location.search).get('view');
if(['messages','feed','profile'].includes(previewView))state.nav=previewView;
if(previewView==='tasks')jumpModule('tasks');
if(previewView==='timetable'){jumpModule('todo');go('timetable','');}
render();
