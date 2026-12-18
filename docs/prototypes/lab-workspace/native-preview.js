'use strict';

// UI-only fixtures, independent of the collaboration module's seed and permissions.
const uiPeople = {
  member: {name:PEOPLE.member, dept:'WeRun', no:'20230101', phone:'13800000001', bio:'WeRun Studio 前端负责人 | 沉迷 Flutter 架构设计'},
  moon: {name:'苏晓月', female:true, dept:'WeRun', no:'20230102', phone:'13800000002', bio:'积极筹备秋季程序设计大赛 | 微服务与分布式数据库'},
  yu: {name:'陈皓宇', dept:'IcePhone', no:'20230205', phone:'13800000003', bio:'IcePhone 移动端团队 | 原生与跨平台技术探索'},
  yi: {name:'林嘉怡', female:true, dept:'IcePhone', no:'20230312', phone:'13800000004', bio:'IcePhone 小程序组 | 跨端互通与全场景交付'},
  lead: {name:PEOPLE.lead, dept:'WeRun', no:'20230105', phone:'13800000005', lead:true},
  xu: {name:PEOPLE.xu, dept:'WeRun', no:'20230106', phone:'13800000006'},
  song: {name:PEOPLE.song, dept:'WeRun', no:'20230107', phone:'13800000007'},
  teacher: {name:PEOPLE.teacher, teacher:true, no:'T10086', phone:'13900000001', bio:'WeRun Studio 指导教师 | 负责产学研项目管理与学术评定'},
  wang: {name:'王振', teacher:true, no:'T10087', phone:'13900000002', bio:'学生组织常态化发展与日常考评'}
};
const uiPosts = [
  {id:'p1', user:'member', time:'2小时前', text:'【WeRun Studio 进展】全新登录注册与即时通讯模块上线，严格遵守头像规范与双栏联系人架构！🚀', photos:['feed-code.jpg','feed-metrics.jpg'], likes:16, comments:2},
  {id:'p2', user:'moon', time:'5小时前', text:'【WeRun 后端组】高并发 WebSocket 网关压测结果出炉，单节点稳定支撑 10k 并发长连接，无内存抖动。💪', photos:['feed-laptop.jpg'], likes:12, comments:1},
  {id:'p3', user:'yu', time:'1天前', text:'【IcePhone 移动端】原生端与跨端引擎混编调优完毕，启动首屏时间从 820ms 降低至 340ms！', photos:[], likes:8, comments:0},
  {id:'p4', user:'yi', time:'2天前', text:'【IcePhone 小程序端】多端代码同构框架方案落地，微信/支付宝双端样式与能力保持 100% 一致。', photos:[], likes:5, comments:0}
];
const uiThreads = [
  ['member','teacher','10:24','周老师您好，移动端 MVVM 架构方案已经升级完成，支持实时消息流与分类联系人。'],
  ['teacher','member','10:31','很好！予安，消息页面的最近会话与联系人置顶分栏一定要清晰解耦。'],
  ['member','teacher','10:49','IcePhone架构演进与需求规范.pdf','file'],
  ['moon','member','09:59','予安，后端微服务 API 规范已经梳理完成，包含登录注册与联系人数据接口。'],
  ['member','moon','10:09','收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！'],
  ['teacher','member','11:04','收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。']
];
const uiRanking = [['moon',18,215,68],['member',12,148,42],['yu',8,64,19],['yi',5,38,12]];
let ui;
function resetReplica(){
  ui={tab:'recent',query:'',appearance:'system',year:2026,month:12,dept:'',reg:{role:'member',dept:'WeRun',gender:'male',lead:false},profiles:{},chats:{},postSequence:0,unread:true,messages:[...uiThreads],posts:uiPosts.map(p=>({...p, liked:p.id==='p1', replies:[]}))};
}
resetReplica();
const uiGlyphs = {
  msg:'<path d="M3 4h18v13H7l-4 3z"/>', msgOn:'<path fill="currentColor" stroke="none" d="M4 3h16a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H7l-5 4V5a2 2 0 0 1 2-2z"/>',
  post:'<rect x="4" y="4" width="16" height="16" rx="1"/><path d="M8 8h8m-8 4h8m-8 4h5"/>', postOn:'<rect x="3" y="3" width="18" height="18" rx="2" fill="currentColor" stroke="none"/><path stroke="var(--fl-bg)" d="M8 8h8m-8 4h8m-8 4h5"/>',
  grid:'<path d="M4 4h6v6H4zM14 4h6v6h-6zM14 14h6v6h-6zM4 14h6v6H4z"/>',
  trend:'<path d="m3 19 6-7 4 4 7-8M4 10l2-2m7-2 1-2m6 0h.01M19 8h2v2"/>', person:'<circle cx="12" cy="8" r="3"/><path d="M5 19v-1c0-4.2 14-4.2 14 0v1z"/>', personOn:'<circle cx="12" cy="8" r="3.5" fill="currentColor" stroke="none"/><path d="M4 20v-1c0-5.3 16-5.3 16 0v1z" fill="currentColor" stroke="none"/>',
  search:'<circle cx="10.5" cy="10.5" r="5.8"/><path d="m15 15 5 5"/>', edit:'<path d="M3 6h11M3 10h8m-8 4h4m3 6 1-4 7-7 3 3-7 7z"/>', moon:'<path d="M21 14a9 9 0 0 1-11-11 9 9 0 1 0 11 11Z"/>', sun:'<circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19m0-14-1.5 1.5m-11 11L5 19"/>',
  lock:'<rect x="5" y="10" width="14" height="12" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3m-4 4v3"/>', team:'<circle cx="9" cy="7" r="2.5"/><path d="M3 18v-1c0-5 12-5 12 0v1zm12-13a2.5 2.5 0 0 1 0 5m3 3c2 .5 3 1.5 3 4v1"/>', school:'<path d="m2 8 10-5 10 5-10 5zm5 3v5c3 3 7 3 10 0v-5m4-2v6"/>',
  heart:'<path d="M12 21 4 13C-1 8 6 2 12 8c6-6 13 0 8 5Z"/>', share:'<circle cx="18" cy="5" r="2.5"/><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="19" r="2.5"/><path d="m8 11 8-4m-8 6 8 4"/>', send:'<path d="m3 3 19 9-19 9 3-9zm3 9h16"/>', close:'<path d="m5 5 14 14M19 5 5 19"/>',
  pinPost:'<path d="M8 3h8m-7 0v7l-3 3h12l-3-3V3m-3 10v8"/>', trash:'<path d="M4 7h16m-14 0 1 14h10l1-14M9 7V4h6v3m-5 3v7m4-7v7"/>', back:'<path d="M19 12H5m7 7-7-7 7-7"/>', plusRing:'<circle cx="12" cy="12" r="9"/><path d="M8 12h8m-4-4v8"/>',
  phone:'<rect x="6" y="2" width="12" height="20" rx="2"/><path d="M10 18h4"/>', mail:'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3 6 9 7 9-7"/>', eye:'<path d="M2 12s4-6 10-6 10 6 10 6-4 6-10 6-10-6-10-6z"/><circle cx="12" cy="12" r="2.5"/>', dots:'<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>',
  photo:'<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8" cy="8" r="1.5"/><path d="m3 17 5-5 4 3 4-5 5 6"/>', inbox:'<path d="M4 4h16l2 12v4H2v-4zm-2 12h6l2 2h4l2-2h6"/>', trophy:'<path d="M8 3h8v7a4 4 0 0 1-8 0zm0 2H4v3a4 4 0 0 0 4 4m8-7h4v3a4 4 0 0 1-4 4m-4 2v5m-4 2h8"/>',
  badge:'<rect x="3" y="5" width="18" height="14" rx="2"/><circle cx="8" cy="10" r="1.5"/><path d="M5.5 15h5m3-5h4m-4 4h4"/>'
};
function uiIcon(key){return uiGlyphs[key]?`<span class="ico" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${uiGlyphs[key]}</svg></span>`:I(key);}
const uiButton=(label,action,id='',icon='',cls='')=>`<button type="button" class="fl-btn ${cls}" data-act="ui-${action}" data-id="${E(id)}">${icon?uiIcon(icon):''}${E(label)}</button>`;
const uiIconButton=(label,action,id,icon)=>`<button type="button" class="fl-icon" aria-label="${E(label)}" title="${E(label)}" data-act="ui-${action}" data-id="${E(id)}">${uiIcon(icon)}</button>`;
const uiUser=(id)=>({...uiPeople[id],...ui.profiles[id]});
const uiContactIds=()=>Object.keys(uiPeople).filter(id=>id!==state.role&&!['xu','song'].includes(id));
const uiDepartment=(person)=>person.teacher?'管理员/教师':person.dept;
const uiBadge=(person)=>`<small class="fl-badge ${person.teacher?'fl-badge-accent':''}">${person.teacher?'管理员/教师':person.lead?'部门负责人':'学生'}</small>`;
const uiAvatar=(person,size=40,unread=false)=>`<span class="fl-avatar ${person.female?'fl-avatar-female':''}" style="--avatar-size:${size}px" aria-hidden="true">${E(person.name.slice(-1))}${unread?'<span class="fl-unread">1</span>':''}</span>`;
const uiName=(person)=>`<span class="fl-name"><strong>${E(person.name)}</strong>${uiBadge(person)}</span>`;
const uiEmpty=(title,sub='',glyph='inbox')=>`<div class="fl-empty">${uiIcon(glyph)}<b>${E(title)}</b>${sub?`<p>${E(sub)}</p>`:''}</div>`;
const uiNight=()=>ui.appearance==='dark'||(ui.appearance==='system'&&matchMedia('(prefers-color-scheme: dark)').matches);
const uiChatPrefs=(partner)=>(ui.chats[`${state.role}:${partner}`]??={mute:false,pin:false});
const uiUnread=()=>state.role==='member'&&ui.unread&&!ui.chats['member:teacher']?.mute;
const uiPostDate=(post)=>post.date||`12-18 ${{p1:'09:09',p2:'06:09',p3:'08:30',p4:'09:12'}[post.id]||'14:00'}`;
const uiAuth=()=>state.nav==='auth';
const uiDetail=()=>state.route?.type?.startsWith('ui-');
const uiOn=()=>!['work','reviewStats'].includes(state.nav);
function uiNavGlyph(icon,active){const key={chat:'msg',feed:'post',layers:'grid',stats:'trend',user:'person'}[icon];return uiIcon(active&&uiGlyphs[`${key}On`]?`${key}On`:key);}
function uiHeader(){
  const {type,id}=state.route||{};
  if(type==='ui-room'){
    const person=uiUser(id);
    return `<div class="fl-bar">${uiBack()}<button class="fl-room-user" data-act="ui-member" data-id="${id}">${uiAvatar(person,34)}<span>${uiName(person)}<small>${E(uiDepartment(person))}</small></span></button>${uiIconButton('聊天设置','chat-options',id,'dots')}</div>`;
  }
  const title={'ui-member':id?uiUser(id).name:'成员主页','ui-post':'动态详情','ui-edit':'更改个人信息','ui-student':id?`${uiUser(id).name} 的发帖明细`:'发帖明细','ui-register':'新成员注册'}[type];
  const postActions=type==='ui-post'?uiIconButton('分享动态','share',id,'share')+uiManagePostButtons(id):'';
  return title?`<div class="fl-bar fl-bar-${type.slice(3)}">${uiBack()}<h2>${E(title)}</h2>${postActions}${type==='ui-edit'?'<button type="submit" form="fl-edit-form" class="fl-btn fl-top-save">保存</button>':''}</div>`:'';
}
const uiBack=()=>`<button type="button" class="fl-icon" aria-label="返回" data-act="back">${uiIcon('back')}</button>`;
function uiPage(){
  const {type,id}=state.route||{};
  if(type==='ui-room')return uiRoom(id);
  if(type==='ui-member')return uiMemberPage(id);
  if(type==='ui-post')return uiPostPage(id);
  if(type==='ui-edit')return uiEditPage();
  if(type==='ui-student')return uiStudentPage(id);
  if(type==='ui-register')return uiRegisterPage();
  if(uiAuth())return uiLoginPage();
  return {messages:uiMessages,feed:uiFeed,stats:uiDashboard,profile:uiProfile}[state.nav]();
}
function uiChatResults(){
  const self=state.role; const q=ui.query.trim().toLowerCase();
  const matches=(id)=>`${uiUser(id).name} ${uiDepartment(uiUser(id))}`.toLowerCase().includes(q);
  if(ui.tab==='recent'){
    const seen=new Map();
    for(const msg of ui.messages)if(msg[0]===self||msg[1]===self){const id=msg[0]===self?msg[1]:msg[0];seen.delete(id);seen.set(id,msg);}
    const rows=[...seen.entries()].reverse().sort(([a],[b])=>Number(uiChatPrefs(b).pin)-Number(uiChatPrefs(a).pin)).filter(([id,msg])=>matches(id)||msg[3].toLowerCase().includes(q));
    return rows.length?rows.map(([id,msg])=>{
      const p=uiUser(id), unread=uiUnread()&&id==='teacher';
      return `<button class="fl-conversation" type="button" data-act="ui-room" data-id="${id}">${uiAvatar(p,50,unread)}<span class="fl-conversation-main"><span>${uiName(p)}<small>${msg[2]}</small></span><span><span>${E(msg[3])}</span><small>${E(uiDepartment(p))}</small></span></span></button>`;
    }).join(''):uiEmpty(q?'未找到匹配会话':'暂无最近会话','','msg');
  }
  return ['WeRun','IcePhone','管理员/教师'].map(dept=>{
    const ids=uiContactIds().filter(id=>uiDepartment(uiUser(id))===dept&&matches(id));
    if(q&&!ids.length)return '';
    return `<section class="fl-card fl-contact"><h3>${uiIcon(dept==='管理员/教师'?'school':'team')}${dept}<small>${ids.length}人</small></h3>${ids.map(id=>{
      const p=uiUser(id);
      return `<div class="fl-contact-row"><button type="button" class="fl-contact-person" data-act="ui-member" data-id="${id}">${uiAvatar(p)}<span>${uiName(p)}<small>${E([p.no,`手机: ${p.phone}`].filter(Boolean).join(' · '))}</small></span></button>${uiButton('发消息','room',id,'','fl-primary')}</div>`;
    }).join('')||'<p>暂无成员</p>'}</section>`;
  }).join('')||uiEmpty('未找到匹配联系人','','team');
}
function uiMessages(){
  const count=new Set(ui.messages.filter(m=>m[0]===state.role||m[1]===state.role).map(m=>m[0]===state.role?m[1]:m[0])).size;
  return `<div class="fl-messages"><label class="fl-search">${uiIcon('search')}<input type="search" aria-label="搜索" placeholder="搜索" value="${E(ui.query)}" data-ui-search></label><div class="fl-chat-tabs" aria-label="会话类型">${[['recent','最近',count],['contacts','联系人',uiContactIds().length]].map(([key,label,n])=>`<button type="button" data-act="ui-chat-tab" data-id="${key}" aria-pressed="${ui.tab===key}">${label}<small>${n}</small></button>`).join('')}</div><div id="fl-chat-results">${uiChatResults()}</div></div>`;
}
function uiRoom(id){
  const self=state.role, partner=uiUser(id);
  return `<div class="fl-docked"><div class="fl-docked-content fl-history" data-ui-room-history>${ui.messages.filter(([from,to])=>(from===self&&to===id)||(from===id&&to===self)).map(([from,,time,text,type])=>`<div class="fl-bubble-row ${from===self?'fl-bubble-own':''}">${uiAvatar(uiUser(from),36)}<div><div class="fl-bubble">${type==='file'?`<span class="fl-file-icon">${uiIcon('file')}</span><span><b>${E(text)}</b><small>2392.6 KB</small></span>`:E(text)}</div><small>${E(time)}${from===self?' · '+(time==='11:04'&&ui.unread?'未读':'已读'):''}</small></div></div>`).join('')}</div><form class="fl-composer" data-ui-form="message" data-id="${id}">${uiIconButton('更多消息类型','attachment','','plusRing')}<input name="text" aria-label="发送即时消息" placeholder="发送即时消息给 ${E(partner.name)}..." required maxlength="300"><button class="fl-icon fl-send" aria-label="发送" title="发送">${uiIcon('send')}</button></form></div>`;
}
function uiMemberPage(id){
  const p=uiUser(id), posts=ui.posts.filter(x=>x.user===id);
  return `<div class="fl-inset fl-member-page"><section class="fl-card fl-member-hero"><div>${uiAvatar(p,68)}<span>${uiName(p)}${p.dept?`<span class="fl-dept-tag">${E(p.dept)}</span>`:''}</span></div>${p.bio?`<p>${E(p.bio)}</p>`:''}</section>${id===state.role?'':uiButton('发消息','room',id,'msg','fl-primary fl-member-send')}
  <section class="fl-card fl-facts">${[[p.teacher?'工号':'学号',p.no,'badge'],['邮箱',p.email,'mail'],['所属部门',p.dept,'team']].filter(([,v])=>v).map(([key,v,icon])=>`<div>${uiIcon(icon)}<span>${key}</span><b>${E(v)}</b></div>`).join('')}</section><h3 class="fl-list-title">TA 发布的动态</h3>${posts.map(p=>uiPostSummary(p)).join('')||uiEmpty('暂无发布的动态','该成员还没有在组织动态社区里发布内容','post')}</div>`;
}
function uiPostSummary(post,rank=false){
  if(rank)return `<article class="fl-card fl-summary"><div><span>${uiIcon('calendar')} 2026-${uiPostDate(post)}</span><span class="fl-dept-tag">互动数: ${post.likes+post.comments+post.replies.length}</span>${uiManagePostButtons(post.id,{onlyDelete:true})}${uiIconButton('查看动态详情','post',post.id,'chev')}</div><button type="button" data-act="ui-post" data-id="${post.id}">${E(post.text)}${post.photos.length?`<small>[附图 ${post.photos.length} 张]</small>`:''}</button></article>`;
  return `<button class="fl-card fl-summary" type="button" data-act="ui-post" data-id="${post.id}">${E(post.text)}${post.photos.length?`<small>${uiIcon('photo')} ${post.photos.length} 张图片</small>`:''}<span><small>${uiPostDate(post)}</small><small>${uiIcon('heart')} ${post.likes}　${uiIcon('msg')} ${post.comments+post.replies.length}</small></span></button>`;
}
function uiManagePostButtons(id,{onlyDelete=false}={}){
  const p=ui.posts.find(x=>x.id===id);if(!p)return '';
  const teacher=isTeacher(state.role);
  return (teacher&&!onlyDelete?uiIconButton(p.pinned?'取消置顶':'置顶动态','pin-post',id,'pinPost'):'')+(teacher?uiIconButton('删除动态','delete-post',id,'trash'):'');
}
function uiFeedCard(post,detail=false){
  const person=uiUser(post.user);
  return `<article class="fl-card fl-post"><header><button type="button" data-act="ui-member" data-id="${post.user}" class="fl-post-author">${uiAvatar(person,detail?46:42)}<span>${uiName(person)}<small>${E(uiDepartment(person))}</small></span></button>${detail?'':`<small>${post.pinned?'置顶 · ':''}${post.time}</small>${uiIconButton('查看动态详情','post',post.id,'chev')}`}</header>
  <p class="fl-post-text" ${detail?'':`role="link" tabindex="0" data-act="ui-post" data-id="${post.id}"`}>${E(post.text)}</p>
  ${post.photos.length?`<div class="fl-photos ${post.photos.length===1?'fl-photos-single':''}">${post.photos.map((img,i)=>`<button type="button" data-act="ui-photo" data-id="${E(img)}" aria-label="查看第 ${i+1} 张动态图片"><img src="./assets/${E(img)}" alt="项目进展示意图 ${i+1}"></button>`).join('')}</div>`:''}
  ${detail?`<small class="fl-post-time">2026年12月${uiPostDate(post).slice(3).replace(' ','日 ')}</small><p class="fl-post-stats"><b>${post.likes}</b> 点赞　 <b>${post.comments+post.replies.length}</b> 评论</p>`:''}<div class="fl-post-actions">${uiButton(String(post.likes),'like',post.id,'heart',post.liked?'fl-liked':'')}${uiButton(String(post.comments+post.replies.length),'post',post.id,'msg')}${uiButton('分享','share',post.id,'share')}</div></article>`;
}
function uiFeed(){return `<div class="fl-feed fl-inset"><header class="fl-feed-bar"><h2>组织动态</h2>${uiIconButton(uiNight()?'切换浅色模式':'切换深色模式','theme-toggle','',uiNight()?'sun':'moon')}${uiButton('发动态','compose','','edit','fl-primary')}</header>${[...ui.posts].sort((a,b)=>Number(b.pinned||false)-Number(a.pinned||false)).map(p=>uiFeedCard(p)).join('')}</div>`;}
function uiPostPage(id){
  const p=ui.posts.find(x=>x.id===id);
  const sample=p.comments?[['teacher','进展不错，继续保持！'],...(p.comments>1?[['moon','期待后续联调！']]:[])]:[];
  return `<div class="fl-docked"><div class="fl-inset fl-docked-content fl-post-detail">${uiFeedCard(p,true)}<h3 class="fl-list-title">全部评论 <small>${p.comments+p.replies.length}</small></h3>${[...sample,...p.replies].map(([id,text])=>{const u=uiUser(id);return `<section class="fl-comment">${uiAvatar(u,34)}<div>${uiName(u)}<p>${E(text)}</p></div></section>`;}).join('')||uiEmpty('还没有评论，留下你的想法吧','','msg')}</div><form class="fl-composer fl-comment-composer" data-ui-form="comment" data-id="${id}"><input name="text" aria-label="友善写评论" placeholder="友善写评论..." required maxlength="300"><button class="fl-icon fl-send" aria-label="发送" title="发送">${uiIcon('send')}</button></form></div>`;
}
const uiModeLabels={system:'跟随系统',light:'浅色模式',dark:'深色模式'};
function uiProfile(){
  const p=uiUser(state.role);
  const rows=([title,sub,action,icon])=>`<button type="button" class="fl-settings-row" data-act="ui-${action}"><span class="fl-settings-icon">${uiIcon(icon)}</span><span><b>${title}</b>${sub?`<small>${sub}</small>`:''}</span>${uiIcon('chev')}</button>`;
  return `<div class="fl-inset fl-profile"><section class="fl-card fl-profile-hero">${uiAvatar(p,68)}<div>${uiName(p)}${p.dept?`<span class="fl-dept-tag">${E(p.dept)}</span>`:''}${p.no?`<small>${p.teacher?'工号':'学号'}: ${E(p.no)}</small>`:''}${p.bio?`<p>${E(p.bio)}</p>`:''}</div></section><section class="fl-card fl-settings">${[['更改个人信息','修改姓名、简介、邮箱、所属部门','edit','edit'],['重置密码','','password','lock']].map(rows).join('')}</section><section class="fl-card fl-settings">${rows(['外观模式',uiModeLabels[ui.appearance],'theme','moon'])}</section><button class="fl-card fl-signout" type="button" data-act="ui-logout">退出登录</button></div>`;
}
function uiField(label,name,{type='text',icon='edit',value='',placeholder='',required=false,attrs=''}={}){
  const id=`fl-field-${name}`;
  return `<div class="fl-field"><label for="${id}">${E(label)}</label><div>${uiIcon(icon)}${type==='textarea'?`<textarea id="${id}" name="${name}" placeholder="${E(placeholder)}" ${attrs}>${E(value)}</textarea>`:`<input id="${id}" name="${name}" type="${type}" value="${E(value)}" placeholder="${E(placeholder)}" ${required?'required':''} ${attrs}>`}${type==='password'?uiIconButton('显示或隐藏密码','visibility',name,'eye'):''}</div></div>`;
}
function uiOptions(name,options,value){return `<div class="fl-options" role="group" aria-label="${{gender:'性别',department:'所属部门',role:'注册身份'}[name]}">${options.map(([key,label])=>`<label><input type="radio" name="${name}" value="${key}" ${value===key?'checked':''}><span>${E(label)}</span></label>`).join('')}</div>`;}
function uiEditPage(){const p=uiUser(state.role);return `<form class="fl-inset fl-form fl-edit-form" id="fl-edit-form" data-ui-form="profile"><div class="fl-edit-avatar">${uiAvatar(p,72)}<small>头像根据姓名末字与性别自动生成</small></div>${uiField('姓名','name',{value:p.name,required:true,attrs:'maxlength="24"'})}<div class="fl-form-row"><b>性别</b>${uiOptions('gender',[['male','男'],['female','女']],p.female?'female':'male')}</div>${uiField('个人简介','bio',{type:'textarea',value:p.bio,placeholder:'写点什么介绍自己...',attrs:'maxlength="160"'})}${uiField('联系电话','phone',{icon:'phone',type:'tel',value:p.phone,attrs:'pattern="[0-9]{11}"',required:true})}${uiField('联系邮箱','email',{type:'email',icon:'mail',value:p.email})}${p.teacher?'':`<section class="fl-form-panel"><b>${uiIcon('team')} 所属部门</b>${p.lead?`<p>${E(p.dept)}</p><small>部门负责人不可自行更换部门</small>`:uiOptions('department',[['IcePhone','IcePhone'],['WeRun','WeRun']],p.dept)}</section>`}<section class="fl-form-panel">${uiBadge(p)} ${p.teacher?'教工号':'学号'} <b>${E(p.no||'—')}</b></section><button class="fl-btn fl-primary">保存更改</button></form>`;}
function uiStatsRows(){return ui.year===2026&&ui.month===10?uiRanking.filter(([id])=>!ui.dept||uiPeople[id].dept===ui.dept):[];}
const uiMonthLabel=()=>`${ui.year}年${ui.month}月`;
function uiDashboard(){
  const rows=uiStatsRows(), top=rows[0], sum=(i)=>rows.reduce((n,r)=>n+r[i],0), current=ui.year===2026&&ui.month===12;
  const metrics=[['post','本月发帖总量',sum(1),'篇','blue'],['heart','累计获赞互动',sum(2),'次','red'],['team','活跃发帖人数',rows.length,'人','green'],['trophy','月度榜首之星',top?uiUser(top[0]).name:'无',`· ${top?.[1]||0}篇`,'gold']];
  return `<div class="fl-inset fl-dashboard"><section class="fl-card fl-stat-filter"><div class="fl-month-row">${uiIconButton('上一个月','month-step','-1','back')}${uiButton(uiMonthLabel(),'month-picker','','calendar','fl-month-btn')}<button class="fl-icon" type="button" aria-label="下一个月" data-act="ui-month-step" data-id="1" ${current?'disabled':''}>${uiIcon('chev')}</button>${uiButton('导出','stat-export','','download','fl-export-btn')}</div><div class="fl-stat-depts">${uiIcon('team')}<span>部门:</span>${[['','全部部门'],['WeRun','WeRun'],['IcePhone','IcePhone']].map(([id,name])=>`<button class="fl-btn" type="button" data-act="ui-stat-dept" data-id="${id}" aria-pressed="${ui.dept===id}">${ui.dept===id?uiIcon('checkCircle'):''}${name}</button>`).join('')}</div></section>
  <section class="fl-metrics">${metrics.map(([icon,label,n,unit,tone])=>`<div class="fl-card fl-metric fl-tone-${tone}"><span>${uiIcon(icon)}${label}</span><strong>${E(n)}</strong> <small>${unit}</small></div>`).join('')}</section>
  <header class="fl-stat-title"><h3>学生发帖量排名与明细</h3><small>共 ${rows.length} 名学生</small></header>${rows.map(([id,n],i)=>{const p=uiUser(id);return `<button class="fl-card fl-rank" type="button" data-act="ui-student" data-id="${id}"><span class="fl-rank-row"><small class="fl-rank-number">${i+1}</small>${uiAvatar(p)}<span class="fl-rank-name"><b>${E(p.name)}</b> <small>${E(p.no)}</small><small>${E(p.dept)}</small></span><span class="fl-rank-count"><b>${n} 篇</b><small>穿透详情 ${uiIcon('chev')}</small></span></span><span class="fl-rank-meter"><span style="width:${Math.round(n/top[1]*100)}%"></span></span></button>`;}).join('')||uiEmpty('该月无统计数据','请更换月份或部门条件后重试')}</div>`;
}
function uiStudentPage(id){
  const p=uiUser(id), [,count=0,likes=0,comments=0]=uiStatsRows().find(r=>r[0]===id)||[], posts=ui.posts.filter(x=>x.user===id);
  return `<div class="fl-inset fl-student-page"><section class="fl-card fl-student-summary">${uiAvatar(p,48)}<div><span><b>${E(p.name)}</b> <small>学号: ${E(p.no)}</small></span><small>${E(p.dept)} · 统计月份: ${ui.year}-${String(ui.month).padStart(2,'0')}</small><small><b>发帖: ${count} 篇</b>　获赞: ${likes}　评论: ${comments}</small></div></section>${posts.length?posts.map(p=>uiPostSummary(p,true)).join(''):uiEmpty('该月无发帖记录','','post')}</div>`;
}
function uiMonthDialog(year=ui.year){
  const content=`<div class="fl-picker-year">${uiIconButton('上一年','month-year',year-1,'back')}<b>${year} 年</b><button type="button" class="fl-icon" aria-label="下一年" data-act="ui-month-year" data-id="${year+1}" ${year>=2026?'disabled':''}>${uiIcon('chev')}</button></div><div class="fl-month-grid">${Array.from({length:12},(_,i)=>`<button type="button" class="fl-btn ${year===ui.year&&i+1===ui.month?'fl-primary':''}" data-act="ui-choose-month" data-id="${year}-${i+1}">${i+1}月</button>`).join('')}</div><div class="fl-picker-shortcuts">${uiButton('当月','choose-month','2026-12')}${uiButton('上月','choose-month','2026-11')}</div>`;
  if(sheet.open)sheet.querySelector('.fl-dialog-body').innerHTML=content;
  else uiDialog('选择统计月份',content,{bottom:true});
}
const uiBrand=()=>'<img class="fl-brand-image" src="./assets/hit_bg.png" alt="哈尔滨工业大学">';
function uiLoginPage(){return `<div class="fl-auth-wrap"><form class="fl-form fl-auth-form" data-ui-form="login" autocomplete="off">${uiBrand()}<h1>IcePhone - WeRun Studio</h1><h2>账号登录</h2>${uiField('手机号','phone',{icon:'phone',placeholder:'请输入11位手机号',type:'tel',value:uiUser(state.role).phone,required:true,attrs:'inputmode="numeric" pattern="[0-9]{11}"'})}${uiField('密码','password',{icon:'lock',type:'password',placeholder:'请输入登录密码',required:true,attrs:'autocomplete="off"'})}<small>若忘记密码，请联系管理员重置</small><span role="alert" class="fl-form-error"></span><button class="fl-btn fl-primary">登 录</button><p>没有账号？ ${uiButton('新成员注册','register')}</p></form></div>`;}
function uiRegisterScope(){const r=ui.reg;return r.role==='teacher'?'<small>管理员/教师注册需要邀请，提交时输入邀请码。</small>':`<section class="fl-form-panel"><b>${uiIcon('team')} 所属部门</b>${uiOptions('department',[['IcePhone','IcePhone'],['WeRun','WeRun']],r.dept)}<label class="fl-switch"><span>是否为部门负责人<small>负责人注册需要部门邀请</small></span><input type="checkbox" role="switch" name="lead" ${r.lead?'checked':''}></label></section>${uiField('学号','number',{icon:'badge'})}`;}
function uiRegisterPage(){const r=ui.reg;return `<form class="fl-form fl-auth-form fl-register" data-ui-form="register" autocomplete="off">${uiBrand()}<p>创建您的成员档案，开启组织协同与学术交流</p>${uiField('手机号','phone',{icon:'phone',placeholder:'用于登录识别',type:'tel',required:true,attrs:'pattern="[0-9]{11}"'})}${uiField('密码','password',{icon:'lock',type:'password',placeholder:'至少6位常用字符',required:true,attrs:'minlength="6" autocomplete="off"'})}${uiField('姓名','name',{placeholder:'真实姓名，末字将作为固定头像',required:true,attrs:'maxlength="24"'})}<div class="fl-form-row"><b>性别</b>${uiOptions('gender',[['male','男'],['female','女']],r.gender)}</div>${uiField('邮箱','email',{type:'email',icon:'mail',placeholder:'组织通知与认证邮箱'})}<div class="fl-form-row"><b>注册身份</b>${uiOptions('role',[['member','学生'],['teacher','管理员/教师']],r.role)}</div><div id="fl-register-scope">${uiRegisterScope()}</div><button class="fl-btn fl-primary">立即注册并登录</button><p>已有账号？ ${uiButton('立即登录','login')}</p></form>`;}
function uiDialog(title,body,{bottom=false,submit,confirm='确定',danger=false}={}){
  lastTrigger=document.activeElement;submitForm=submit||null;
  sheet.classList.add('fl-dialog');sheet.classList.toggle('fl-bottom',bottom);sheet.classList.toggle('fl-dark',uiNight());
  const heading=`<header><h2 id="modal-title">${E(title)}</h2>${bottom||!submit?uiIconButton('关闭','dismiss','','close'):''}</header>`;
  const content=`${heading}<div class="fl-dialog-body">${body}</div>`;
  sheet.innerHTML=submit?`<form>${content}<p class="form-error" role="alert"></p><footer>${uiButton('取消','dismiss')}<button class="fl-btn fl-primary ${danger?'fl-danger':''}">${E(confirm)}</button></footer></form>`:content;
  sheet.showModal();
}
function uiMore(action,id,el){
  if(action==='ui-dismiss'){sheet.close();return;}
  if(action==='ui-chat-tab'){ui.tab=id;render(true);screen.querySelector(`[data-id="${id}"][data-act="ui-chat-tab"]`)?.focus();return;}
  if(action==='ui-room'&&state.role==='member'&&id==='teacher')ui.unread=false;
  if(['ui-member','ui-post','ui-room','ui-student','ui-edit'].includes(action)){
    if(action==='ui-student'&&!isTeacher(state.role))return;
    if(action==='ui-member'&&state.route?.type==='ui-room'&&state.route.prev?.type==='ui-member'&&state.route.prev.id===id)state.route=state.route.prev;
    else if(action==='ui-room'&&state.route?.type==='ui-member'&&state.route.prev?.type==='ui-room'&&state.route.prev.id===id)state.route=state.route.prev;
    else go(action,id);
    render();screen.focus({preventScroll:true});return;
  }
  if(action==='ui-theme-toggle'){ui.appearance=uiNight()?'light':'dark';render(true);return;}
  if(action==='ui-theme'){uiDialog('外观模式',Object.entries(uiModeLabels).map(([mode,label])=>`<button type="button" class="fl-theme-option" data-act="ui-theme-set" data-id="${mode}" aria-pressed="${ui.appearance===mode}">${uiIcon({system:'phone',light:'sun',dark:'moon'}[mode])}${label}${ui.appearance===mode?uiIcon('checkCircle'):''}</button>`).join(''),{bottom:true});return;}
  if(action==='ui-theme-set'){ui.appearance=id;sheet.close();render(true);return;}
  if(action==='ui-password'){uiDialog('重置密码',['当前密码','新密码','确认新密码'].map((title,i)=>uiField(title,`pw${i}`,{icon:'lock',type:'password',required:true,attrs:i?'minlength="6"':''})).join(''),{confirm:'保存',submit:(d)=>{
    check(d.get('pw1')===d.get('pw2'),'两次输入的新密码不一致');check(d.get('pw0')!==d.get('pw1'),'新密码不能与当前密码相同');return '仅演示密码表单，未修改任何账号。';
  }});return;}
  if(action==='ui-visibility'){const p=el.closest('.fl-field')?.querySelector('input');if(p)p.type=p.type==='password'?'text':'password';return;}
  if(action==='ui-logout'){uiDialog('退出登录确认','<p>确定要退出当前账号并返回登录页面吗？</p>',{confirm:'退出',danger:true,submit:()=>{state.nav='auth';state.route=null;return '';}});return;}
  if(action==='ui-login'||action==='ui-register'){state.nav='auth';state.route=action==='ui-register'?{type:action,id:''}:null;render();screen.focus({preventScroll:true});return;}
  if(action==='ui-like'){const p=ui.posts.find(x=>x.id===id);p.likes+=p.liked?-1:1;p.liked=!p.liked;render(true);screen.querySelector(`[data-act="ui-like"][data-id="${id}"]`)?.focus({preventScroll:true});return;}
  if(action==='ui-share'){const p=ui.posts.find(x=>x.id===id);if(p&&navigator.clipboard){navigator.clipboard.writeText(p.text).then(()=>toast('动态内容已复制到剪贴板。')).catch(()=>toast('浏览器未允许复制。'));}else toast('此环境不支持复制。');return;}
  if(action==='ui-photo'){uiDialog('动态图片',`<img class="fl-photo-preview" src="./assets/${E(id)}" alt="项目进展示意图">`);sheet.classList.add('fl-photo-dialog');return;}
  if(action==='ui-compose'){
    uiDialog('发布组织动态',`<textarea name="text" aria-label="动态内容" placeholder="分享今天的工作、技术心得或组织动态..." maxlength="500" required></textarea><div class="fl-publish-actions">${uiButton('添加配图 · 0/3','media-preview','','photo')}<button class="fl-btn fl-primary">立即发布</button></div>`,{bottom:true,submit:(d)=>{const text=String(d.get('text')||'').trim();check(text,'请填写动态内容');ui.posts.unshift({id:`demo${++ui.postSequence}`,user:state.role,time:'刚刚',text,photos:[],likes:0,comments:0,replies:[],liked:false});return '已发布演示动态。';}});
    sheet.classList.add('fl-publish-dialog');return;
  }
  if(action==='ui-chat-options'){
    const p=uiUser(id), prefs=uiChatPrefs(id);
    const toggle=(name,heading,description,icon)=>`<label class="fl-switch fl-chat-pref">${uiIcon(icon)}<span><b>${heading}</b><small>${description}</small></span><input type="checkbox" role="switch" aria-label="${heading}" data-chat-pref="${name}" data-partner="${id}" ${prefs[name]?'checked':''}></label>`;
    uiDialog('聊天设置',`<button class="fl-chat-settings-person" type="button" data-act="ui-dismiss-member" data-id="${id}">${uiAvatar(p,52)}<span>${uiName(p)}<small>${E([uiDepartment(p),p.no].filter(Boolean).join(' · '))}</small></span>${uiIcon('chev')}</button><section>${toggle('mute','消息免打扰','开启后该会话不再显示未读红点提示','bell')}${toggle('pin','置顶会话','将该会话固定显示在最近列表最前方','pinPost')}</section>${uiButton('清空聊天记录','clear-chat',id,'','fl-clear-chat')}`,{bottom:true});sheet.classList.add('fl-chat-settings');return;
  }
  if(action==='ui-dismiss-member'){sheet.close();uiMore('ui-member',id,el);return;}
  if(action==='ui-clear-chat'){toast('仅展示清空入口，原型不删除会话。');return;}
  if(action==='ui-pin-post'&&isTeacher(state.role)){const p=ui.posts.find(x=>x.id===id);p.pinned=!p.pinned;render(true);return;}
  if(action==='ui-delete-post'){
    const p=ui.posts.find(x=>x.id===id);if(!p||!isTeacher(state.role))return;
    uiDialog('删除动态确认','<p>确认删除这条演示动态吗？不会影响实际 App。</p>',{danger:true,confirm:'确认删除',submit:()=>{ui.posts=ui.posts.filter(x=>x.id!==id);if(state.route?.type==='ui-post'&&state.route.id===id)state.route=state.route.prev;return '已删除本次演示中的动态。';}});return;
  }
  if(action==='ui-attachment'){uiDialog('发送多媒体或文件',`<div class="fl-media-options">${[['相册选择','photo'],['拍摄照片','photo'],['文件 / 文档','file']].map(([label,icon])=>uiButton(label,'media-preview','',icon)).join('')}</div>`,{bottom:true});return;}
  if(action==='ui-media-preview'){toast('图片和文件仅展示入口，原型不上传文件。');return;}
  if(!isTeacher(state.role)||state.nav!=='stats')return;
  if(action==='ui-month-picker'){uiMonthDialog();return;}
  if(action==='ui-month-year'){uiMonthDialog(Number(id));return;}
  if(action==='ui-choose-month'){[ui.year,ui.month]=id.split('-').map(Number);sheet.close();render();return;}
  if(action==='ui-month-step'){const d=new Date(ui.year,ui.month-1+Number(id),1);ui.year=d.getFullYear();ui.month=d.getMonth()+1;render();return;}
  if(action==='ui-stat-dept'){ui.dept=id;render(true);return;}
  if(action==='ui-stat-export'){
    const rows=uiStatsRows();if(!rows.length){toast('该月无统计数据');return;}
    const csv=[['姓名','学号','部门','发帖','获赞'],...rows.map(([id,n,likes])=>{const p=uiPeople[id];return [p.name,p.no,p.dept,n,likes];})];
    const url=URL.createObjectURL(new Blob(['\ufeff'+csv.map(row=>row.join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}));
    const a=document.createElement('a');a.href=url;a.download=`学生发帖统计-${ui.year}-${ui.month}-演示.csv`;a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);toast('已导出本地演示报表。');
  }
}
function uiRefreshAvatar(form){
  const p=uiUser(state.role), name=form.elements.name.value.trim()||p.name, female=form.elements.gender.value==='female';
  const avatar=form.querySelector('.fl-edit-avatar .fl-avatar');avatar.classList.toggle('fl-avatar-female',female);avatar.textContent=name.slice(-1);
}
document.addEventListener('input',e=>{
  const el=e.target;
  if(el.matches('[data-ui-search]')){ui.query=el.value;document.querySelector('#fl-chat-results').innerHTML=uiChatResults();}
  if(el.form?.dataset.uiForm==='profile'&&el.name==='name')uiRefreshAvatar(el.form);
});
document.addEventListener('change',e=>{
  const el=e.target;
  if(el.form?.dataset.uiForm==='profile'&&el.name==='gender')uiRefreshAvatar(el.form);
  if(el.dataset.chatPref){uiChatPrefs(el.dataset.partner)[el.dataset.chatPref]=el.checked;return;}
  if(el.form?.dataset.uiForm!=='register')return;
  if(el.name==='role'){ui.reg.role=el.value;ui.reg.lead=false;document.querySelector('#fl-register-scope').innerHTML=uiRegisterScope();}
  if(el.name==='gender')ui.reg.gender=el.value;
  if(el.name==='department')ui.reg.dept=el.value;
  if(el.name==='lead')ui.reg.lead=el.checked;
});
document.addEventListener('keydown',e=>{if(e.target.matches('.fl-post-text[data-act]')&&['Enter',' '].includes(e.key)){e.preventDefault();e.target.click();}});
function uiSubmit(e){
  const f=e.target, kind=f.dataset.uiForm;if(!kind)return;
  e.preventDefault();const d=new FormData(f), value=(k)=>String(d.get(k)||'').trim(), id=f.dataset.id;
  if(kind==='login'){
    const role=['member','lead','teacher'].find(id=>uiUser(id).phone===value('phone'));
    if(!role||value('password')!=='123456'){f.querySelector('.fl-form-error').textContent='请使用演示手机号和演示密码 123456。';return;}
    showRole(role);state.nav='messages';ui.tab='recent';ui.query='';
  }else if(kind==='register'){
    if(ui.reg.role==='teacher'||ui.reg.lead){uiDialog('邀请注册',`<p>${ui.reg.role==='teacher'?'请输入管理员/教师邀请码。':`请输入适用于 ${E(ui.reg.dept)} 的部门负责人邀请码。`}</p>${uiField('邀请码','invite',{icon:'lock',required:true,attrs:'maxlength="128"'})}`,{confirm:'确认注册',submit:()=> '仅演示邀请注册表单，未验证或创建账号。'});return;}
    toast('仅演示学生注册表单，不创建真实账号。');return;
  }else if(kind==='profile'){
    if(!value('name')){toast('请输入姓名');return;}
    const p=uiUser(state.role);ui.profiles[state.role]={name:value('name'),bio:value('bio'),phone:value('phone'),email:value('email'),female:value('gender')==='female',dept:p.lead||p.teacher?p.dept:value('department')};if(!p.lead&&!p.teacher)state.memberDepts[state.role]=ui.profiles[state.role].dept;state.route=state.route?.prev||null;toast('个人资料已保存到本次演示。');
  }else if(kind==='message'||kind==='comment'){
    if(!value('text'))return;
    if(kind==='message')ui.messages.push([state.role,id,'刚刚',value('text')]);
    else ui.posts.find(p=>p.id===id).replies.push([state.role,value('text')]);
    render(true);const active=screen.querySelector(`[data-ui-form="${kind}"] input`);active?.focus({preventScroll:true});return;
  }
  render();screen.focus({preventScroll:true});
}
document.addEventListener('submit',uiSubmit);
