# IcePhone / WeRun Studio 后端服务 (Spring Boot 模块)

> 本模块为 **IcePhone / WeRun Studio 组织成员管理系统** 的统一高可用后端服务，采用 **Spring Boot 3 + Java 17 + MyBatis-Plus + MySQL / H2 + JWT** 架构。

---

## 一、 技术栈与核心配置

| 组件 | 选型与版本 | 说明 |
| :--- | :--- | :--- |
| **基础运行环境** | Java 17 (OpenJDK 17+) | 严格匹配 Spring Boot 3 基准 |
| **应用框架** | Spring Boot 3.2.5 | 现代化轻量级企业框架 |
| **持久层框架** | MyBatis-Plus 3.5.5 | 单表极简 CRUD，兼顾复杂统计与聚合查询 |
| **数据库** | MySQL 8.x / H2 Database | 生产连接 MySQL；本地提供开箱即用 H2 兼容模式 |
| **安全与认证** | BCrypt + java-jwt (4.4.0) | 密码哈希加密，JWT 验签与服务端会话撤销 |
| **API 文档** | SpringDoc OpenAPI 3 (2.3.0) | 交互式接口文档 (`/swagger-ui.html`) |
| **构建管理** | Apache Maven 3.9+ | 依赖管理与打包 |
| **默认监听端口** | **`8088`** | 避开本地常见 8080 端口占用 |

---

## 二、 运行与调试方式

### 1. 零配置快速启动 (内置内存库与 Flyway 自动迁移)
项目默认启用 `dev` 配置文件，采用兼容 MySQL 模式的 H2 内存库配合 Flyway 自动建表与注入演示数据，**无需手动建表或输入数据库密码**即可直接运行：
```bash
# 方式 A：Maven 启动
cd backend
mvn spring-boot:run

# 方式 B：Jar 包启动
java -jar target/icephone-server-1.0.0-SNAPSHOT.jar
```
启动成功后控制台输出：
```
Tomcat started on port 8088 (http) with context path ''
Started IcePhoneApplication in 5.468 seconds
```

### 2. 生产 / 本地真实 MySQL 启动
如需连接本地或生产 MySQL（3306 端口）：
```bash
# 激活 mysql 配置文件，并通过环境变量或参数指定数据库密码与 JWT 密钥（至少 32 字节的随机密钥；非 dev 环境无默认值）
java -jar target/icephone-server-1.0.0-SNAPSHOT.jar --spring.profiles.active=mysql --MYSQL_PWD=您的MySQL密码 --JWT_SECRET=您的随机强密钥
```

### 3. API 交互式文档与详细规范
服务启动后，在浏览器访问：
- **Swagger UI 交互界面**：[http://localhost:8088/swagger-ui.html](http://localhost:8088/swagger-ui.html)
- **OpenAPI v3 JSON**：[http://localhost:8088/v3/api-docs](http://localhost:8088/v3/api-docs)
- **完整离线接口文档 (Markdown)**：详见 [API_DOCUMENTATION.md](API_DOCUMENTATION.md)（含请求响应报文、字段约束、错误码与 WebSocket 协议实测样例）

---

## 三、 第一阶段核心 API 规范

所有接口遵循统一包装格式：`{ "code": 200, "message": "...", "data": ..., "timestamp": ... }`。

### 1. 身份认证模块 (`/api/auth`)
- `POST /api/auth/login`：手机号 + 密码登录，返回双 Token 与用户信息。
- `POST /api/auth/refresh`：轮换 Refresh Token 并签发新的 Access Token。
- `POST /api/auth/logout`：使用 Refresh Token 撤销当前设备会话。
- `POST /api/auth/register`：成员注册。强制校验组织架构规范：
  - 学生角色必须属于 `WeRun`（前端/后端）或 `IcePhone`（移动端/小程序端）；
  - 教师角色固定归类为 `教师` 且 `organization` 为空。

### 2. 用户与通讯录模块 (`/api/user`)
- `GET /api/user/me`：携带 `Authorization: Bearer <Token>` 获取当前登录成员资料。
- `PUT /api/user/profile`：更新当前用户资料（支持修改姓名、简介、邮箱、手机号及重新选择技术部门）。
- `GET /api/user/contacts`：查询组织全体成员通讯录列表（教师置顶，学生按 WeRun / IcePhone 树状排序）。
- `GET /api/user/{id}`：查询指定成员公开资料。

### 3. 即时通讯单聊模块 (`/api/chat` & `/ws/chat`)
- `GET /api/chat/conversations`：获取当前登录用户的“最近”会话列表（包含联系人头像字符、最后一条消息与未读计数）。
- `GET /api/chat/messages/{peerUserId}`：分页拉取与指定联系人的历史聊天记录。
- `POST /api/chat/send`：发送单聊消息（HTTP 备用入口，支持 TEXT、IMAGE、FILE）。
- `POST /api/chat/read/{peerUserId}`：标记与指定联系人的未读消息为已读（清零未读数并向对端推送已读回执）。
- `GET /api/chat/unread`：获取当前登录用户的未读消息总数。
- `POST /api/chat/upload`：上传图片或聊天文件，返回静态访问 URL (`/uploads/...`)。
- **WebSocket 实时网关 (`/ws/chat?token=...`)**：
  - 支持 JWT Token 握手鉴权；
  - 心跳保活：客户端上行 `{ "action": "PING" }`，服务端响应 `{ "event": "PONG" }`；
  - 单聊发送与 ACK：客户端上行 `{ "action": "SEND", "clientMsgId": "...", "receiverId": "...", "content": "...", "msgType": "TEXT" }`，服务端自动入库、双向维护会话、并下发 `{ "event": "ACK", "clientMsgId": "...", "id": "...", "status": "SUCCESS" }`；
  - 实时推送：若接收方在线，服务端主动下发 `{ "event": "MESSAGE", "data": MessageDTO }`；
  - 已读回执：客户端上行 `{ "action": "READ", "peerId": "..." }`，对端在线时收到 `{ "event": "READ_RECEIPT", "peerId": "..." }`。

### 4. 组织动态社区模块 (`/api/feed`)
- `GET /api/feed/posts`：分页获取动态广场流（按时间倒序排列，支持根据 `authorId` 穿透过滤，聚合作者姓名、部门与当前用户点赞状态 `isLiked`）。
- `GET /api/feed/posts/{id}`：获取指定动态详情。
- `POST /api/feed/posts`：发布组织动态（支持图文，JSON 数组存储图片列表）。
- `POST /api/feed/posts/{id}/like`：点赞 / 取消点赞（原子判断与状态切换，数据库唯一索引防重，原子加减点赞计数）。
- `POST /api/feed/posts/{id}/comments`：发表动态评论（支持关联 `parentId` 实现多级回复，原子递增动态评论计数）。
- `GET /api/feed/posts/{id}/comments`：获取指定动态下的全部评论列表（按时间顺序，关联评论人姓名、性别与角色）。
- `DELETE /api/feed/posts/{id}`：删除动态（**仅教师角色可执行**，学生越权直接拦截抛出 `403 Forbidden`；底层事务级联清除动态、点赞与评论记录）。

### 5. 教师端数据看板模块 (`/api/stats`)
- `GET /api/stats/monthly`：获取学生月度发帖排行榜与互动明细（仅教师，支持 `month`, `department` 筛选，默认按发帖量倒序）。
- `GET /api/stats/overview`：获取看板宏观总览指标（仅教师，汇总总发帖数、总获赞量、总评论互动、活跃学生数及月度发帖榜首）。
- `GET /api/stats/students/{studentId}/posts`：穿透查看指定学生在某月发布的全部动态详情（仅教师，支持一键审查管理与删帖联动）。
- `GET /api/stats/export`：导出月度学生发帖统计 CSV 报表（仅教师，内置 UTF-8 BOM，Excel 双击打开不乱码）。

---

## 四、 内置演示成员账号 (与移动端 Mock 一致)

统一初始登录密码为：**`123456`**

| 姓名 | 手机号 (账号) | 身份角色 | 一级部门 | 二级方向 | 学号/工号 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **李云泽** | `13800000001` | 学生 | WeRun | 前端 | 20230101 |
| **苏晓月** | `13800000002` | 学生 | WeRun | 后端 | 20230102 |
| **陈皓宇** | `13800000003` | 学生 | IcePhone | 移动端 | 20230205 |
| **林嘉怡** | `13800000004` | 学生 | IcePhone | 小程序端 | 20230312 |
| **周明辉** | `13900000001` | 教师 | - | 教师 | T10086 |
| **王振** | `13900000002` | 教师 | - | 教师 | T10087 |

---

## 五、 自动化测试

运行全量单元与集成测试：
```bash
cd backend
mvn test
```
包含：
- `AuthServiceTest`（认证、加密、部门规则拦截，6 个用例）
- `UserControllerTest`（MockMvc 端到端鉴权，4 个用例）
- `ChatServiceTest`（IM 消息持久化、幂等防重、双向会话维护、未读数与已读回执，5 个用例）
- `ChatControllerTest`（IM RESTful 接口与文件上传测试，5 个用例）
- `ChatWebSocketIntegrationTest`（真实 WebSocket 握手鉴权、PING/PONG 与单聊发送 ACK，2 个用例）

全量测试通过率 **100%（22/22 全部通过）**。
