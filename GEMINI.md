# GEMINI.md - IcePhone / WeRun Studio 项目协作规范与工程准则

> 本文件为 **IcePhone / WeRun Studio 组织成员管理系统** 项目内部局部准则（Local Rules），所有参与本项目的 AI 智能体与协作者均须严格遵守。

---

## 一、 项目背景与核心需求基准

1. **项目名称**：IcePhone / WeRun Studio 
2. **核心目标**：为学校内部组织提供跨端协同管理系统，分为**学生端**与**教师端/管理员端**。
3. **三大核心业务模块**：
   - **即时通讯 (IM)**：仿微信点对点单聊，**不需要群聊**。支持文本、表情、图片、文件，具备未读标记与已读反馈。
   - **组织动态社区 (Feed)**：仿微博动态流。支持图文发布、点赞、多级评论。
   - **教师端数据看板 (Stats Board)**：教师端专属功能，统计汇总所有学生的发帖数据（按月度/时间范围统计发帖量、互动量），并支持**点击学生穿透查看其所发的全部帖子详情**，支持报表导出。
4. **多端演进顺序**：
   - **第一阶段（当前）**：Flutter 移动端高保真 Demo（纯前端 + Mock 闭环）。
   - **第二阶段**：后端服务开发（Go / Spring Boot + PostgreSQL/MySQL + Redis + WebSocket 网关）。
   - **第三阶段**：Web 端适配（PC 宽屏教师管理工作台与大盘）。

---

## 二、 移动端技术与架构规范 (MVVM 强制要求)

移动端工程必须严格遵循 **MVVM (Model-View-ViewModel)** 分层架构，严禁在 View (Widget) 中混杂数据请求、业务状态计算或本地存储逻辑。

### 1. 分层职责定义
```
mobile/lib/
├── core/                  # 全局基础设施 (Theme, Constants, Utils)
├── data/                  # [Model 层 & 数据源]
│   ├── models/            # 纯 Dart 数据实体 (User, Message, Post, Comment, MonthlyStat)
│   ├── repositories/      # 抽象仓储接口 (IChatRepo, IFeedRepo, IStatsRepo)
│   └── mock/              # 离线 Mock 仓储实现 (后续可无缝切换至 ApiClient)
├── viewmodels/            # [ViewModel 层]
│   │                      # 继承 ChangeNotifier 或 StateNotifier，管理界面独立状态、
│   │                      # 处理业务交互逻辑并通知 View 刷新，与 Widget 解耦
│   ├── auth_viewmodel.dart
│   ├── chat_viewmodel.dart
│   ├── feed_viewmodel.dart
│   └── stats_viewmodel.dart
└── views/                 # [View 层]
    │                      # 仅负责 UI 渲染与捕获用户交互事件，完全由 ViewModel 驱动
    ├── common/            # 通用原子组件与骨架
    ├── chat/              # 会话列表页、单聊对话详情页 (仿微信)
    ├── feed/              # 动态广场页、发帖弹窗、评论抽屉 (仿微博)
    └── stats/             # 教师端月度发帖数据统计看板与穿透详情页
```

### 2. 前端设计与 UI 约束禁令 (严格遵守)
- 🚫 **禁止刺眼撞色与花哨多余动画**：UI 配色应呈现校园学术与组织沉稳感（推荐深靛蓝/墨灰/雅白质感）。
- 🚫 **禁止硬编码大量色值**：必须统一从 `Theme.of(context)` 或 `AppTheme` 读取语义化颜色（`colorScheme.primary`, `surfaceContainer`, `outlineVariant` 等）。
- 🚫 **禁止元素拥挤与页面贴边**：严格保证合理的呼吸间距（Padding 12~16dp 起步），组件与卡片层次分明。
- 📐 **布局优先自适应**：弹性使用 `Expanded`、`Flexible`、`LayoutBuilder`，避免在不同手机屏幕上出现固定宽高的溢出 (RenderFlex overflow)。

---

## 三、 GitHub 多人协作与仓库安全准则

1. **项目私密性**：本项目为组织内部系统，设定为 Private 仓库，严禁向公共代码库泄露组织人员信息与测试数据。
2. **凭据安全禁令 (Rule 4 & 6)**：
   - 严禁提交任何密钥文件：包含 `*.keystore`、`*.jks`、`key.properties`、`.env`、私钥证书。
   - 所有本地构建产物（`build/`、`.dart_tool/`）必须由根目录 `.gitignore` 过滤，必要时检查.gitignore，确定无遗漏。
3. **分支与提交规范**：
   - 稳定分支 `main`，开发集成分支 `dev`，功能分支 `feature/*`。
   - 提交信息语义化（`feat:`, `fix:`, `refactor:`, `docs:`）。
   - 必须通过 Pull Request 进行代码审查合入。

---

## 四、 沟通与协作准则

1. 每次工作任务完成后，必须同步将改动要点、历史目的、完成状态整理到项目根目录的 **`README.md`** 中，确保不同智能体与协作者上下文连贯。必要时也要适当维护项目内部GEMINI.md的内容。
2. 代码改动必须优先提供**可直接运行、逻辑分层明确、注释精简关键**的代码。
