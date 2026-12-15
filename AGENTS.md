# AGENTS.md - IcePhone / WeRun Studio 项目协作规范与工程准则

> 本文件为 **IcePhone / WeRun Studio 组织成员管理系统** 的项目协作开发规范，所有参与本项目的 AI 智能体与人类协作者均须严格遵守。

---

## 一、 项目背景与核心需求基准

1. **项目名称**：IcePhone / WeRun Studio
2. **核心目标**：为学校内部组织提供跨端协同管理系统，分为**学生端**与**教师端/管理员端**。
3. **三大核心业务模块**：
   - **即时通讯 (IM)**：仿微信点对点单聊，**不需要群聊**。支持文本、表情、图片、文件，具备未读标记与已读反馈。
   - **组织动态社区 (Feed)**：仿微博动态流。支持图文发布、点赞、多级评论，教师角色具备删帖管理权限。
   - **教师端数据看板 (Stats Board)**：教师端专属功能，统计汇总所有学生的发帖数据（按月度/时间范围统计发帖量、互动量），并支持**点击学生穿透查看其所发的全部帖子详情**，支持 CSV 报表导出。
4. **多端演进规划**：
   - **第一阶段**：Flutter 移动端客户端（已完成 MVVM 分层与服务端联调接入）。
   - **第二阶段**：后端服务（Spring Boot 3 + MyBatis-Plus + MySQL + WebSocket 网关，已完成核心模块并支持容器化部署）。
   - **第三阶段**：Web 端适配（PC 宽屏教师管理工作台与大盘）。

---

## 二、 移动端技术与架构规范 (MVVM 强制要求)

移动端工程必须严格遵循 **MVVM (Model-View-ViewModel)** 分层架构，严禁在 View (Widget) 中混杂数据请求、业务状态计算或本地存储逻辑。

### 1. 分层职责定义
```text
mobile/lib/
├── core/                  # 全局基础设施 (Theme, Network/ApiClient, Storage/SQLite)
├── data/                  # [Model 层 & 数据源]
│   ├── models/            # 纯 Dart 数据实体 (User, Message, Post, Comment, MonthlyStat)
│   ├── repositories/      # 抽象仓储接口及 Http 远程实现 (repositories/http/)
│   └── mock/              # 离线 Mock 仓储实现 (可用于本地演示与单元测试)
├── viewmodels/            # [ViewModel 层]
│   │                      # 继承 ChangeNotifier，管理界面独立状态、
│   │                      # 处理业务交互逻辑并通知 View 刷新，与 Widget 解耦
│   ├── auth_viewmodel.dart
│   ├── chat_viewmodel.dart
│   ├── feed_viewmodel.dart
│   └── stats_viewmodel.dart
└── views/                 # [View 层]
    │                      # 仅负责 UI 渲染与捕获用户交互事件，完全由 ViewModel 驱动
    ├── common/            # 通用原子组件与背景骨架
    ├── chat/              # 会话列表页、单聊对话详情页 (仿微信)
    ├── feed/              # 动态广场页、发帖弹窗、评论抽屉 (仿微博)
    └── stats/             # 教师端月度发帖数据统计看板与穿透详情页
```

### 2. 前端设计与 UI 约束禁令 (严格遵守)
- 🚫 **禁止刺眼撞色与花哨多余动画**：UI 配色应呈现校园学术与组织沉稳感（深靛蓝/墨灰/雅白质感）。
- 🚫 **禁止硬编码大量色值**：必须统一从 `Theme.of(context)` 或 `AppTheme` 读取语义化颜色（`colorScheme.primary`、`surfaceContainer`、`outlineVariant` 等）。
- 🚫 **禁止元素拥挤与页面贴边**：严格保证合理的呼吸间距（Padding 12~16dp 起步），组件与卡片层次分明。
- 📐 **布局优先自适应**：弹性使用 `Expanded`、`Flexible`、`LayoutBuilder`，避免在不同手机屏幕上出现固定宽高的溢出 (`RenderFlex overflow`)。

---

## 三、 后端工程规范与前后端接口联调约定

### 1. 后端分层与安全红线 (Spring Boot 3)
- **严格分层**：遵循 `Controller -> Service -> Mapper -> Entity` 职责边界，禁止在 Controller 中直接编写业务逻辑或数据库查询。
- **统一响应与异常**：接口统一返回 `Result<T>` 包装结构；业务错误统一抛出 `BusinessException(code, message)`，由 `GlobalExceptionHandler` 集中处理，禁止将未脱敏堆栈直接暴露给客户端。
- **身份与权限边界**：接口一律通过 `UserContext`（由 `JwtInterceptor` 从合法 Access Token 解析）获取当前登录用户 ID 与角色，**严禁直接信任前端传入的 `userId` 或 `role` 参数**；管理类接口（如删帖、数据看板）必须在 Service 层强校验 `TEACHER` 角色权限。
- **参数校验**：请求 DTO 必须使用 `jakarta.validation` 注解（`@Valid`、`@NotBlank` 等）校验入参合法性。

### 2. 前后端联调与 API 文档同步规范
- **环境一致**：后端本地默认以 `dev`（H2 内存库 + Flyway）零配置启动，监听 `8088` 端口；移动端默认自适应指向本地 `8088` 端口。
- **契约先行与文档同步**：后端新增或修改 REST 接口、字段结构、错误码或 `/ws/chat` WebSocket 事件格式时，**必须同步更新** Controller 上的 OpenAPI (`@Operation`) 注解与 [API_DOCUMENTATION.md](backend/API_DOCUMENTATION.md)，并在 Pull Request 描述中注明接口变更，方便前端及时对齐。

---

## 四、 GitHub 多人协作与 Public 公开仓库安全准则

本项目以 **Public（公开）** 形式托管于 GitHub（`IcePhone-mobile/IcePhone-WeRun-Studio`），所有协作者与智能体在编写和提交代码前，必须严格遵守以下安全红线，防止敏感信息泄露：

1. **严禁硬编码服务器地址与运维拓扑**：
   - 禁止在源代码、配置文件、测试代码或文档中写入真实的服务器公网 IP、内网地址、SSH 账号或真实部署路径；
   - 移动端默认地址应保持本地开发自适应（Web/桌面走 `localhost`，Android 模拟器走 `10.0.2.2`），连接远程环境统一通过 `--dart-define=API_URL=<地址>` 在构建或运行时动态注入。
2. **严禁提交密钥文件与生产级凭据**：
   - 禁止提交 `.env`、`*.key`、`*.keystore`、`*.jks`、`*.p12`、`*.pem`、`key.properties` 等敏感文件；
   - `JWT_SECRET`、数据库账号密码及第三方凭证必须通过环境变量或启动参数传入，源码与配置文件中仅允许保留不可用于生产的本地开发占位符（如 `dev-only-...`、`change_me`）；
   - 所有本地构建产物（`build/`、`.dart_tool/`、`target/`）必须由根目录 `.gitignore` 过滤，提交前确认无遗漏。
3. **严禁泄露真实人员信息与运行时数据**：
   - 演示数据（SQL 种子数据、`mock_data.dart`）、自动化测试及接口文档中的姓名、手机号、邮箱、学号/工号必须全部使用虚构脱敏数据；
   - 运行时产生的附件（`**/uploads/*`）、日志（`*.log`）与本地缓存数据库严禁纳入版本控制，只保留 `.gitkeep` 占位。
4. **生产部署最小暴露原则**：
   - 线上部署务必关闭 H2 Console、Swagger UI 等调试接口，数据库端口（如 `3306`）仅允许本机或内网访问，禁止直接暴露于公网；正式对外服务优先启用 HTTPS / WSS 加密传输。
5. **分支开发、提交规范与 Git Hook**：
   - **主干分支**：稳定发布分支为 `main`，日常开发集成分支为 `develop`。**严禁直接在 `main` 或 `develop` 分支上直接编写与提交业务代码**。
   - **新建分支强制要求**：每次开发新需求、修复 Bug 或调整文档，**必须基于最新的 `develop`（紧急修复基于 `main`）创建独立新分支**后再进行开发与提交（如 `feature/<模块>-<简述>`、`fix/<问题>-<简述>`、`docs/<内容>`），开发自测完成后通过 **Pull Request** 审核合入目标分支。
   - **语义化提交规范**：提交信息必须遵循 `<type>(<scope>): <subject>` 或 `<type>: <subject>` 格式，允许类型包括 `feat`、`fix`、`refactor`、`docs`、`style`、`test`、`chore`、`perf`、`ci`、`build`、`revert`；项目根目录 `.githooks/commit-msg` 已配置自动校验钩子，首次拉取仓库后执行以下命令启用：
     ```bash
     git config core.hooksPath .githooks
     ```
   - **推送前自检与应急**：`git push` 前执行 `git diff --cached` 自检；一旦误提交敏感信息至公开分支，须立即在服务端轮换密钥与密码，并清理 Git 提交历史。

---

## 五、 数据库变更与 Flyway 自动迁移规范

为确保多人协作与多环境（本地开发 H2/MySQL、自动化测试、生产部署）数据库结构严格一致，本项目已集成 **Flyway** 自动化版本迁移引擎，所有数据库脚本统一存放于 `backend/src/main/resources/db/migration/`：

```text
backend/src/main/resources/db/migration/
├── V1__init.sql                # 全量基线：建表结构 + 初始脱敏演示数据 (永久冻结)
├── V2__add_user_avatar.sql     # 增量迁移示例：新增字段/改表 (注意双下划线 __)
└── V3__add_post_index.sql      # 增量迁移示例：补充索引或数据订正
```

### 开发者日常协作规范
1. **拉取即自动同步**：每天 `git pull` 获取最新代码后直接启动 Spring Boot 后端，Flyway 会自动比对数据库中的 `flyway_schema_history` 记录表，按版本号顺序自动执行所有尚未运行过的增量 SQL 脚本，**无需人工记忆和手动跑脚本**。
2. **命名严格遵循 Flyway 格式**：新增脚本必须使用 `V<递增版本号>__<简短英文描述>.sql` 命名（注意：`V` 大写，版本号与描述之间为**两个下划线 `__`**，如 `V2__add_xxx.sql`）。多人同时开发若发生版本号冲突，合入前须调整为更高版本号。
3. **历史脚本不可变禁令**：**严禁修改任何已经提交并执行过的历史 `V*__*.sql` 文件（包括 `V1__init.sql`）**，否则 Flyway 会因 Checksum（校验和）不匹配而阻断服务启动；同时严禁仅在本地或服务器数据库手动改表而不提交迁移脚本。
4. **存量旧库首次接入说明**：系统已配置 `baseline-on-migrate: true` 与 `baseline-version: 1`。已存在历史表数据的本地或线上 MySQL 在首次升级重启时，会自动打上 V1 基线标记并跳过 `V1__init.sql`，后续仅自动执行 `V2` 及以上的新增迁移脚本。
5. **跨库兼容与隐私红线**：迁移脚本必须同时兼容 MySQL 8.4 与单元测试 H2 (`MODE=MySQL`)，提交前须运行 `mvn test` 验证；所有脚本中严禁出现真实师生姓名、手机号、邮箱或生产凭据。

---

## 六、 沟通与协作准则

1. **`README.md` 与 `AGENTS.md` 职责分离**：
   - `README.md` 仅用于展示项目简介、核心功能、环境要求与快速启动说明，不记录开发流水账；
   - 本文件 (`AGENTS.md`) 作为团队与智能体统一遵守的协作开发规范，如有工程规范演进需同步更新。
   - 每次工作任务完成后，将阶段改动要点、任务状态整理到本地记录文件 `.local/time_point.md`（不纳入版本控制），以便上下文交接。
2. **Pull Request 合并前自检门禁**：
   - 首次拉库已启用钩子：`git config core.hooksPath .githooks`；
   - 涉及移动端改动须通过：`cd mobile && flutter analyze`（0 错误 0 警告）与 `flutter test`；
   - 涉及后端或数据库迁移脚本改动须通过：`cd backend && mvn test`；
   - 提交前执行 `git diff --cached` 确认无真实 IP、密钥、凭据或个人隐私信息泄露。
3. **代码交付标准**：代码改动必须优先提供**可直接运行、逻辑分层明确、注释精简关键**的代码，并尽量覆盖单元测试与静态分析检查。
