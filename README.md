# IcePhone / WeRun Studio 组织成员管理系统

## 1. 项目简介

本项目是专为学校内部组织定制的成员协同管理客户端与中后台系统，分为**学生端**与**教师端/管理员端**，覆盖 Flutter 跨平台移动端与高可用 Spring Boot 后端服务（后续将持续演进 Web 宽屏管理工作台）。

- **代码仓库**：[https://github.com/IcePhone-mobile/IcePhone-WeRun-Studio](https://github.com/IcePhone-mobile/IcePhone-WeRun-Studio)
- **项目协作与开发规范**：请查阅 [AGENTS.md](AGENTS.md)

---

## 2. 核心功能与业务设计

### 组织架构与成员体系
- **组织分类**：
  - **学生成员**划分为 **`WeRun`**（细分：**前端** / **后端**）与 **`IcePhone`**（细分：**移动端** / **小程序端**）；
  - **教师 / 指导老师**统一归类为 **`教师`** 部门。
- **姓名末字头像系统**：统一提取用户真实姓名的最后一个汉字作为头像标识，按性别区分柔和浅蓝与浅粉底色，视觉风格沉稳统一。
- **双 Token 身份认证**：支持 11 位手机号注册/登录、Access Token + Refresh Token 静默无感续签，以及个人信息在线修改。

### 成员即时通讯 (IM)
- **置顶双栏架构**：分为 **最近** 与 **联系人** 双栏。
  - **最近**：仅展示发生过真实消息交互的会话，支持未读小红点提示、已读状态同步与增量实时更新；
  - **联系人**：严格按组织树状分类展示（教师置顶，学生按组织与技术部门分组），支持下拉手势刷新通讯录。
- **仿微信点对点单聊**：支持文本、相册选图、相机拍照及文件/文档发送，具备本地 SQLite 离线缓存、消息发送状态机（发送中/成功/失败一键重发）与 WebSocket 实时通信能力。

### 组织动态社区 (Feed)
- **仿微博动态流**：支持多图与文本动态发布、点赞微动效、多级评论抽屉与独立动态详情页。
- **教师删帖管理权限**：仅教师身份可在动态广场、动态详情页与数据穿透明细中执行违规动态删除（含防误触二次确认弹窗及级联数据清理）。

### 教师端数据看板 (Stats Board)
- **月度发帖统计**：教师专属数据大盘，支持相邻月份步进、跨年份月份面板快速切换与组织/部门筛选。
- **明细穿透与报表导出**：支持点击任意学生查看其全部发帖详情，并支持一键导出带 UTF-8 BOM 的标准 CSV 统计报表。

---

## 3. 工程结构与技术栈

```text
IcePhone-WeRun-Studio/
├── mobile/          # Flutter 跨平台客户端 (MVVM 架构, Provider, SQLite, HTTP/WS)
├── backend/         # Spring Boot 3 后端 (Java 17, MyBatis-Plus, MySQL/H2, JWT, WebSocket)
├── deploy/          # Docker Compose 容器化编排与 Nginx 反向代理配置
├── docs/            # 架构与双 Token 认证机制深度解析文档
├── AGENTS.md        # 团队协作、Git/Public 安全红线与数据库迁移规范
└── README.md        # 项目介绍与功能说明
```

---

## 4. 本地快速启动

### 前置环境要求
- **后端**：JDK 17+、Apache Maven 3.9+（本地开发默认内置 H2 内存库，无需提前安装 MySQL）
- **移动端**：Flutter SDK（Dart `^3.13.1`）、Android SDK 36（真机/模拟器调试需具备 `compileSdk 36`）
- **协作者首次拉库**：建议先启用项目提交规范钩子：
  ```bash
  git config core.hooksPath .githooks
  ```

### 启动后端服务 (`backend/`)
默认激活 `dev` 配置（内置 H2 内存数据库 + Flyway 自动建表与种子数据），开箱即用：
```bash
cd backend
mvn spring-boot:run
```
- 后端默认监听端口：`8088`
- 若需连接本地或生产 **MySQL 8.x**，请通过参数激活 `mysql` 配置并传入环境变量：
  ```bash
  SPRING_PROFILES_ACTIVE=mysql MYSQL_HOST=localhost MYSQL_USER=root MYSQL_PWD=您的密码 JWT_SECRET=自定义32位以上随机密钥 mvn spring-boot:run
  ```

### 启动移动端客户端 (`mobile/`)
`ApiClient` 默认自适应本地后端地址（Web/桌面端走 `http://localhost:8088`，Android 模拟器走 `http://10.0.2.2:8088`）：
```bash
cd mobile
flutter pub get
flutter run
```
- 如需真机联调或连接指定后端地址，可通过构建参数动态注入：
  ```bash
  flutter run --dart-define=API_URL=http://<目标服务地址>:8088
  ```
