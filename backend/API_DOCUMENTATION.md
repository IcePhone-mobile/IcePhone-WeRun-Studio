# IcePhone / WeRun Studio 后端服务接口文档

> **版本**：v1.4.0 (补全会议预约与协作通知中心接口)
> **服务协议**：HTTP/1.1 & WebSocket (RFC 6455)  
> **基础请求地址**：`http://localhost:8088`  
> **WebSocket 网关地址**：`ws://localhost:8088/ws/chat`  
> **Swagger UI 交互式文档**：[http://localhost:8088/swagger-ui.html](http://localhost:8088/swagger-ui.html)  
> **OpenAPI v3 JSON**：[http://localhost:8088/v3/api-docs](http://localhost:8088/v3/api-docs)

---

## 目录
- [一、 全局接口规范与接入说明](#一-全局接口规范与接入说明)
  - [1.1 统一响应结构](#11-统一响应结构)
  - [1.2 业务状态码定义](#12-业务状态码定义)
  - [1.3 身份鉴权机制 (JWT)](#13-身份鉴权机制-jwt)
  - [1.4 组织部门与角色约束规则](#14-组织部门与角色约束规则)
  - [1.5 预置系统演示账号](#15-预置系统演示账号)
- [二、 身份认证模块 (`/api/auth`)](#二-身份认证模块-apiauth)
  - [2.1 手机号与密码登录](#21-手机号与密码登录)
  - [2.2 新成员注册](#22-新成员注册)
  - [2.3 刷新当前会话](#23-刷新当前会话)
  - [2.4 退出当前会话](#24-退出当前会话)
- [三、 用户与通讯录模块 (`/api/user`)](#三-用户与通讯录模块-apiuser)
  - [3.1 获取当前登录用户资料](#31-获取当前登录用户资料)
  - [3.2 更新当前登录用户资料](#32-更新当前登录用户资料)
  - [3.3 获取组织全体通讯录列表](#33-获取组织全体通讯录列表)
  - [3.4 根据 ID 查询指定成员资料](#34-根据-id-查询指定成员资料)
  - [3.5 重置本人密码](#35-重置本人密码)
- [四、 即时通讯单聊模块 (`/api/chat`)](#四-即时通讯单聊模块-apichat)
  - [4.1 获取当前用户的最近会话列表](#41-获取当前用户的最近会话列表)
  - [4.2 分页拉取与指定联系人的历史聊天记录](#42-分页拉取与指定联系人的历史聊天记录)
  - [4.3 发送单聊消息 (HTTP 方式)](#43-发送单聊消息-http-方式)
  - [4.4 标记与指定联系人的消息为已读](#44-标记与指定联系人的消息为已读)
  - [4.5 获取当前用户的未读消息总数](#45-获取当前用户的未读消息总数)
  - [4.6 上传聊天图片或文件附件](#46-上传聊天图片或文件附件)
  - [4.7 清空与指定联系人的聊天记录](#47-清空与指定联系人的聊天记录)
- [五、 WebSocket 实时网关协议 (`/ws/chat`)](#五-websocket-实时网关协议-wschat)
  - [5.1 握手连接与鉴权](#51-握手连接与鉴权)
  - [5.2 心跳保活信令 (PING / PONG)](#52-心跳保活信令-ping--pong)
  - [5.3 单聊发送信令与 ACK 回执 (SEND / ACK)](#53-单聊发送信令与-ack-回执-send--ack)
  - [5.4 实时新消息推达 (MESSAGE)](#54-实时新消息推达-message)
  - [5.5 已读反馈与回执 (READ / READ_RECEIPT)](#55-已读反馈与回执-read--read_receipt)
  - [5.6 错误通知信令 (ERROR)](#56-错误通知信令-error)
- [六、 组织动态社区模块 (`/api/feed`)](#六-组织动态社区模块-apifeed)
  - [6.1 分页获取动态列表 (广场流 / 成员专属动态流)](#61-分页获取动态列表-广场流--成员专属动态流)
  - [6.2 获取指定动态详情](#62-获取指定动态详情)
  - [6.3 发布组织动态 (图文)](#63-发布组织动态-图文)
  - [6.4 点赞 / 取消点赞 (原子切换)](#64-点赞--取消点赞-原子切换)
  - [6.5 对动态发表评论 (支持多级评论)](#65-对动态发表评论-支持多级评论)
  - [6.6 获取指定动态的评论列表](#66-获取指定动态的评论列表)
  - [6.7 删除动态 (教师端专属权限)](#67-删除动态-教师端专属权限)
  - [6.8 置顶 / 取消置顶动态 (教师端专属权限)](#68-置顶--取消置顶动态-教师端专属权限)
- [七、 教师端数据看板模块 (`/api/stats`)](#七-教师端数据看板模块-apistats)
  - [7.1 获取学生月度发帖排行榜与互动明细](#71-获取学生月度发帖排行榜与互动明细)
  - [7.2 获取数据看板宏观总览指标](#72-获取数据看板宏观总览指标)
  - [7.3 穿透查看指定学生在某月发布的全部动态详情](#73-穿透查看指定学生在某月发布的全部动态详情)
  - [7.4 导出月度学生发帖统计 CSV 报表](#74-导出月度学生发帖统计-csv-报表)
- [八、 实验室协作任务模块 (`/api/tasks`)](#八-实验室协作任务模块-apitasks)
  - [8.1 角色权限、时间与写入约定](#81-角色权限时间与写入约定)
  - [8.2 接口清单](#82-接口清单)
  - [8.3 核心视图与状态机](#83-核心视图与状态机)
  - [8.4 任务统计口径](#84-任务统计口径)
  - [8.5 联调示例](#85-联调示例)
- [九、 会议预约模块 (`/api/meetings`)](#九-会议预约模块-apimeetings)
  - [9.1 范围、权限与文本/时间规则](#91-范围权限与文本时间规则)
  - [9.2 接口清单](#92-接口清单)
  - [9.3 统计口径与示例](#93-统计口径与示例)
- [十、 协作通知中心模块 (`/api/notifications`)](#十-协作通知中心模块-apinotifications)
  - [10.1 接口清单](#101-接口清单)
  - [10.2 事件类型与路由约定](#102-事件类型与路由约定)
- [十一、 常用调试脚本与用例](#十一-常用调试脚本与用例)

---

## 一、 全局接口规范与接入说明

### 1.1 统一响应结构
所有 HTTP REST 接口均返回标准的 JSON 结构：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": { ... },
  "timestamp": 1729220000000
}
```

### 1.2 业务状态码定义
| 状态码 (`code`) | 含义与触发场景 |
| :--- | :--- |
| `200` | **成功**：业务逻辑执行成功 |
| `400` | **参数错误**：字段缺失、格式不符合校验规则（手机号非法、密码长度不够等） |
| `401` | **未授权**：未提供 Token、Token 已过期、签名非法或会话已撤销 |
| `403` | **无权限**：角色权限受限（如学生尝试访问教师管理操作） |
| `404` | **未找到**：目标用户、会话或资源不存在 |
| `409` | **状态或版本冲突**：任务已流转、重复审批、结项条件未满足，或提交的 `expectedVersion` 已过期 |
| `500` | **系统业务错误**：服务器内部异常或数据库操作失败 |

### 1.3 身份鉴权机制 (JWT)
除白名单接口（登录 `/api/auth/login`、注册 `/api/auth/register`、使用 Refresh Token 鉴权的 `/api/auth/refresh` 与 `/api/auth/logout`、静态附件 `/uploads/**`、API文档）外，所有 HTTP 请求均须在请求头中携带 Bearer Token：
```http
Authorization: Bearer <您的JWT_Token>
```

### 1.4 组织部门与角色约束规则
- `role: STUDENT`：学生，`organization` 为 `IcePhone` 或 `WeRun`。`UserDTO.departmentLead: true` 表示已生效的部门负责人资格；负责人仍是 `STUDENT`，不能访问现有动态数据看板，也不能删帖或置顶。
- `role: TEACHER`：管理员/教师，`organization: null`、`departmentLead: false`。保留现有教师权限，不拆出新的管理员角色。
- `subDepartment` 已废弃，支持旧客户端读取历史数据和提交兼容值，可为 `null`；新版不发送、不展示此字段。不能根据历史二级方向或简介推断负责人。
- 成员资料统一使用 `UserDTO`：注册、登录、本人资料、联系人详情、通讯录和会话 `partner` 中的 `departmentLead` 均为布尔值，不返回任何邀请信息。

### 1.5 预置系统演示账号
初始密码统一为：**`123456`**

以下均为演示账号；学生默认不是部门负责人。生产环境在开放服务前必须停用或更换演示账号的默认密码并撤销演示会话，尤其是具备教师权限的演示账号。

| 姓名 | 手机号 (登录账号) | 身份角色 | 所属部门 | 学号/工号 | 头像末字 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **李云泽** | `13800000001` | 学生 (`STUDENT`) | `WeRun` | 20230101 | 泽 (浅蓝底) |
| **苏晓月** | `13800000002` | 学生 (`STUDENT`) | `WeRun` | 20230102 | 月 (浅红底) |
| **陈皓宇** | `13800000003` | 学生 (`STUDENT`) | `IcePhone` | 20230205 | 宇 (浅蓝底) |
| **林嘉怡** | `13800000004` | 学生 (`STUDENT`) | `IcePhone` | 20230312 | 怡 (浅红底) |
| **周明辉** | `13900000001` | 管理员/教师 (`TEACHER`) | - | T10086 | 辉 (浅蓝底) |
| **王振** | `13900000002` | 管理员/教师 (`TEACHER`) | - | T10087 | 振 (浅蓝底) |

---

## 二、 身份认证模块 (`/api/auth`)

### 2.1 手机号与密码登录
- **路径**：`POST /api/auth/login`
- **鉴权要求**：无需 Token（公开接口）
- **请求头**：`Content-Type: application/json`
- **请求体 (Request Body)**：
```json
{
  "phone": "13800000001",
  "password": "password123"
}
```
- **参数说明**：
  - `phone` (String, 必填)：11 位有效手机号码
  - `password` (String, 必填)：登录密码
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "登录成功",
  "data": {
    "token": "<与 accessToken 相同，兼容旧客户端>",
    "accessToken": "<Access Token>",
    "refreshToken": "<Refresh Token>",
    "expiresIn": 1800,
    "user": {
      "id": "u_student_1",
      "phone": "13800000001",
      "name": "李云泽",
      "gender": 1,
      "role": "STUDENT",
      "organization": "WeRun",
      "departmentLead": false,
      "subDepartment": "前端",
      "studentOrTeacherId": "20230101",
      "email": "liyunze@hit.edu.cn",
      "bio": "WeRun Studio 前端负责人 | 沉迷 Flutter 架构设计",
      "createTime": "2026-10-13T17:15:00",
      "avatarChar": "泽"
    }
  },
  "timestamp": 1729220000000
}
```

---

### 2.2 新成员注册

- **路径**：`POST /api/auth/register`，无需 Access Token，使用 `Content-Type: application/json`。
- **公共字段**：`phone`（11 位且唯一）、`password`（6～32 字符且不超过 72 个 UTF-8 字节）、`name`（2～20 字）、`gender`（`1` 男，`2` 女）必填；`studentOrTeacherId`、`email`、`bio` 选填。
- **按身份提交**：

  | 身份 | 请求字段 |
  | --- | --- |
  | 普通学生 | `role: "STUDENT"`、`organization: "IcePhone"` 或 `"WeRun"`；`departmentLead` 省略或为 `false`，不传 `inviteCode`。 |
  | 部门负责人 | `role: "STUDENT"`、`departmentLead: true`、`organization` 为邀请绑定部门，`inviteCode` 为部门负责人邀请。 |
  | 管理员/教师 | `role: "TEACHER"`、`inviteCode` 为管理员/教师邀请；不传 `organization` 和 `departmentLead`，个人资料字段不变。 |

- **请求示例（负责人）**：

  ```json
  {
    "phone": "13711112222",
    "password": "password123",
    "name": "演示成员",
    "gender": 1,
    "role": "STUDENT",
    "organization": "WeRun",
    "departmentLead": true,
    "inviteCode": "<由发放人私下提供的 43 字符邀请码>"
  }
  ```

- **成功**：返回与登录一致的双 Token 和 `user`，邀请码不回传。邀请在注册事务内原子核销；注册未提交不消耗邀请。
- **错误**：缺失邀请、无效、过期、已使用或与身份/部门不符，返回业务 `code: 403`；部门不合法或组合不合法（例如 `TEACHER` 同时勾选负责人）返回 `400`。不向客户端透露某个邀请的实际受邀身份或部门。
- **兼容**：旧学生客户端仍可提交匹配的 `subDepartment`；旧版管理员/教师注册没有邀请入口，不能继续注册，但既有账号可正常登录。新版配套发出前不要用无邀请模式作为临时回退。
- **发放**：由有数据库操作权限的受信任人员通过 [邀请发放说明](scripts/REGISTRATION_INVITES.md) 发放。没有公共发放接口，也不授予普通教师发放管理员/教师邀请的权力。

---

### 2.3 刷新当前会话

- **路径**：`POST /api/auth/refresh`，无需 `Authorization` 头。
- **请求**：`{"refreshToken":"<当前 Refresh Token>"}`。
- **成功**：`data` 包含 `accessToken`、`refreshToken`、`expiresIn`（秒），客户端必须一并替换，不能并发或盲目自动重试同一个 Refresh Token。
- **失效**：过期、撤销、错误类型或已使用的 Refresh Token 返回业务 `code: 401`。再次使用已经轮换的合法令牌会撤销该设备会话，不影响同账号其他设备。
- **时限**：Access Token 默认 30 分钟；会话从登录起绝对有效期默认 14 天，刷新不延长该上限。升级前无会话 ID 的 Token 需要重新登录。

### 2.4 退出当前会话

- **路径**：`POST /api/auth/logout`。请求同刷新接口，即使 Access Token 已过期也可退出。
- **成功**：`code: 200`，撤销该 Refresh Token 所属会话；重复请求或凭证已失效也返回成功，不透露会话是否存在。缺字段或字段格式不符返回校验错误。
- **影响**：该会话的 Access Token 与 Refresh Token 均不能再通过验证。已连接的聊天 WebSocket 在下一次接收/推送时重新校验并关闭失效连接（关闭码 `1008`）；已进入业务处理的请求不回滚。

---

## 三、 用户与通讯录模块 (`/api/user`)

### 3.1 获取当前登录用户资料
- **路径**：`GET /api/user/me`
- **鉴权要求**：需要 Token (`Authorization: Bearer <Token>`)
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "id": "u_student_1",
    "phone": "13800000001",
    "name": "李云泽",
    "gender": 1,
    "role": "STUDENT",
    "organization": "WeRun",
    "departmentLead": false,
    "subDepartment": "前端",
    "studentOrTeacherId": "20230101",
    "email": "liyunze@hit.edu.cn",
    "bio": "WeRun Studio 前端负责人 | 沉迷 Flutter 架构设计",
    "createTime": "2026-10-13T17:15:00",
    "avatarChar": "泽"
  },
  "timestamp": 1729220000000
}
```

---

### 3.2 更新当前登录用户资料
- **路径**：`PUT /api/user/profile`
- **鉴权要求**：需要 Token
- **请求体 (Request Body)**：
```json
{
  "name": "李云泽 (新)",
  "bio": "全栈技术探索中",
  "email": "yunze_new@hit.edu.cn",
  "phone": "13800000001",
  "organization": "WeRun"
}
```
- **参数说明**：
  - 普通学生可以修改一级部门；部门负责人提交其他部门返回业务 `403`，不能把权限带到另一个部门；管理员/教师无所属学生部门。
  - `role`、`departmentLead` 和邀请不能在资料编辑中修改或生效。新版不发送 `subDepartment`；普通学生切换部门时未发送该字段，清除旧方向。其他资料规则不变。
- **响应体示例 (200 OK)**：返回更新后的最新 `UserDTO`。

---

### 3.3 获取组织全体通讯录列表
- **路径**：`GET /api/user/contacts`
- **鉴权要求**：需要 Token
- **功能说明**：返回所有成员，按角色、一级部门和姓名排序。新版按 `IcePhone`、`WeRun`、`管理员/教师` 展示，不根据历史方向分组。
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": [
    {
      "id": "u_teacher_1",
      "name": "周明辉",
      "role": "TEACHER",
      "organization": null,
      "departmentLead": false,
      "subDepartment": "教师",
      "avatarChar": "辉",
      "phone": "13900000001",
      "email": "zhoumh@hit.edu.cn"
    },
    {
      "id": "u_student_1",
      "name": "李云泽",
      "role": "STUDENT",
      "organization": "WeRun",
      "departmentLead": false,
      "subDepartment": "前端",
      "avatarChar": "泽"
    }
  ],
  "timestamp": 1729220000000
}
```

---

### 3.4 根据 ID 查询指定成员资料
- **路径**：`GET /api/user/{id}`
- **鉴权要求**：需要 Token
- **路径参数**：`id` (String, 必填) - 用户主键 ID，如 `u_student_2`
- **响应体示例 (200 OK)**：返回该成员的 `UserDTO`，角色、部门和负责人字段与通讯录一致。

---

### 3.5 重置本人密码

- **路径**：`PUT /api/user/password`，需要 Bearer Access Token；账号由当前会话决定，不接收目标用户 ID。
- **请求**：`{"currentPassword":"<当前密码>","newPassword":"<新密码>"}`。新密码至少 12 个字符，最多 72 个 UTF-8 字节，不能与当前密码相同。
- **结果**：`code: 200` 表示密码已更新、该账号全部设备会话已撤销，客户端应清理本地登录态并使用新密码重新登录。参数无效或当前密码错误返回业务 `400`，不撤销会话；未登录或会话失效返回 `401`。
- 此接口不是忘记密码找回接口，也不提供管理员重置功能。

---

## 四、 即时通讯单聊模块 (`/api/chat`)

### 4.1 获取当前用户的最近会话列表
- **路径**：`GET /api/chat/conversations`
- **鉴权要求**：需要 Token
- **功能说明**：对应移动端消息页的“最近”分栏。返回与当前用户发生过消息往来的联系人列表，按最新消息时间倒序排列。
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": [
    {
      "id": "conv_u_student_1_u_teacher_1",
      "partner": {
        "id": "u_teacher_1",
        "name": "周明辉",
        "gender": 1,
        "role": "TEACHER",
        "departmentLead": false,
        "subDepartment": "教师",
        "avatarChar": "辉"
      },
      "lastMessage": {
        "id": "msg_4",
        "clientMsgId": "c_4",
        "senderId": "u_teacher_1",
        "receiverId": "u_student_1",
        "content": "收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。",
        "msgType": "TEXT",
        "isRead": false,
        "timestamp": "2026-10-13T17:55:00"
      },
      "unreadCount": 1,
      "updatedAt": "2026-10-13T17:55:00"
    }
  ],
  "timestamp": 1729220000000
}
```

---

### 4.2 查询与指定联系人的历史聊天记录（游标分页）
- **路径**：`GET /api/chat/messages/{peerUserId}`
- **鉴权要求**：需要 Token
- **路径参数**：`peerUserId` (String, 必填) - 聊天对象用户 ID
- **查询参数 (Query Params)**：
  - `beforeSeq` (Long, 选填) - 游标：拉取 `seq < beforeSeq` 的更早消息；留空则返回最新一页
  - `limit` (Integer, 选填, 默认 30, 最大 100) - 游标模式每页条数；服务端按 `seq` 倒序查询后再按升序返回
  - `page` / `size` (Integer, 已弃用) - 仅当未传 `beforeSeq` 与 `limit` 且显式传 `page` 时保留旧版兼容
- **响应体示例 (200 OK)**：返回 `MessageDTO[]`（含权威 `pairKey`、`seq`、`recalled`、`isRead`）。
```json
{
  "code": 200,
  "message": "操作成功",
  "data": [
    {
      "id": "msg_1",
      "clientMsgId": "c_1",
      "pairKey": "u_student_1:u_teacher_1",
      "seq": 1,
      "senderId": "u_student_1",
      "receiverId": "u_teacher_1",
      "content": "周老师您好，移动端 MVVM 架构方案已经升级完成，支持实时消息流与分类联系人。",
      "msgType": "TEXT",
      "fileName": null,
      "fileSize": null,
      "isRead": true,
      "recalled": false,
      "timestamp": "2026-10-13T17:15:00"
    }
  ],
  "timestamp": 1729220000000
}
```

### 4.2.1 单聊增量同步（断线补偿 / seq 空洞补齐）
- **路径**：`GET /api/chat/messages/{peerUserId}/sync`
- **鉴权要求**：需要 Token
- **查询参数**：
  - `afterSeq` (Long, 选填, 默认 0) - 本地已有最大序列号
  - `limit` (Integer, 选填, 默认 100, 最大 200) - 单页拉取上限
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "pairKey": "u_student_1:u_teacher_1",
    "messages": [],
    "hasMore": false,
    "nextAfterSeq": 4,
    "latestSeq": 4,
    "clearedSeq": 0
  },
  "timestamp": 1729220000000
}
```

### 4.2.2 全局会话补偿
- **路径**：`GET /api/chat/sync`
- **鉴权要求**：需要 Token
- **查询参数**：`updatedAfter` (ISO-8601 本地时间, 选填) - 仅返回该时间之后有变更的会话；`GET /api/chat/conversations` 同样支持此可选参数
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "serverTime": "2026-12-25T10:30:00",
    "conversations": [],
    "totalUnreadCount": 0
  },
  "timestamp": 1729220000000
}
```

---

### 4.3 发送单聊消息 (HTTP 方式)
- **路径**：`POST /api/chat/send`
- **鉴权要求**：需要 Token
- **说明**：HTTP 方式发送消息，适合降级或不支持长连接的客户端。若对端在线，服务端仍会通过 WebSocket 实时推达对端。
- **请求体 (Request Body)**：
```json
{
  "clientMsgId": "c_local_timestamp_uuid",
  "receiverId": "u_teacher_1",
  "content": "老师好，这是最新架构文档。",
  "msgType": "TEXT",
  "fileName": null,
  "fileSize": null
}
```
- **参数说明**：
  - `clientMsgId` (String, 必填)：客户端生成的唯一防重 ID，重复提交将被幂等拦截
  - `receiverId` (String, 必填)：接收方用户 ID
  - `content` (String, 必填)：文本正文；图片或文件时为访问 URL
  - `msgType` (String, 选填, 默认 `TEXT`)：`TEXT`、`IMAGE`、`FILE`
  - `fileName` (String, 选填)：文件原始名称（FILE 类型）
  - `fileSize` (Long, 选填)：文件字节大小
- **响应体示例 (200 OK)**：返回持久化后的 `MessageDTO`。

---

### 4.4 标记与指定联系人的消息为已读（支持水位）
- **路径**：`POST /api/chat/read/{peerUserId}`
- **鉴权要求**：需要 Token
- **路径参数**：`peerUserId` (String, 必填) - 聊天对象用户 ID
- **请求体 (选填)**：`{ "upToSeq": 42 }`；省略时默认推进至当前会话最新 `lastSeq`
- **业务行为**：
  1. 仅将 `seq <= upToSeq` 且对方发给当前用户的未读消息置为 `is_read = 1`（防止误标在途新消息）；
  2. 单调推进当前用户 `lastReadSeq` 并重算 `unreadCount`，同时单调推进对端 `peerReadSeq`；
  3. 事务提交后向对端及本人其他在线设备推达含 `pairKey` 与 `upToSeq` 的 `READ_RECEIPT`。
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": null,
  "timestamp": 1729220000000
}
```

---

### 4.5 获取当前用户的未读消息总数
- **路径**：`GET /api/chat/unread`
- **鉴权要求**：需要 Token
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": 3,
  "timestamp": 1729220000000
}
```

---

### 4.6 上传聊天图片或文件附件
- **路径**：`POST /api/chat/upload`
- **鉴权要求**：需要 Token
- **请求格式**：`multipart/form-data`
- **请求参数**：
  - `file` (File, 必填)：要上传的图片 (`.png`, `.jpg`) 或附件 (`.pdf`, `.docx` 等)
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "url": "/uploads/a1b2c3d4e5f6...png",
    "fileName": "demo_screenshot.png",
    "fileSize": 1048576
  },
  "timestamp": 1729220000000
}
```
> **静态资源访问**：上传成功后，可通过 `http://localhost:8088/uploads/xxx` 直接在浏览器或移动端展示与下载。

---

### 4.7 清空与指定联系人的聊天记录（单向水位）
- **路径**：`DELETE /api/chat/conversation/{peerUserId}`
- **鉴权要求**：需要 Token
- **路径参数**：`peerUserId` (String, 必填) - 聊天对象用户 ID
- **业务行为**：
  1. 仅推进当前用户视角的 `clearedSeq = max(clearedSeq, lastSeq)`、`lastReadSeq = max(lastReadSeq, lastSeq)`，置 `unreadCount = 0` 与 `hidden = 1`；
  2. **不物理删除消息，也不影响对端会话与历史**；后续收到新消息（`seq > clearedSeq`）时自动恢复展示；
  3. 移动端同步清理本地 SQLite 中对应的离线消息与会话展示。
- **响应体示例 (200 OK)**：
```json
{
  "code": 200,
  "message": "聊天记录已清空",
  "data": null,
  "timestamp": 1729220000000
}
```

---

## 五、 WebSocket 实时网关协议 (`/ws/chat`)

### 5.1 握手连接与鉴权
客户端建立 WebSocket 长连接时，通过 URL Query 参数传递 JWT Token：
```text
ws://localhost:8088/ws/chat?token=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```
- 服务端 `JwtHandshakeInterceptor` 在握手阶段解析 Token：
  - 校验成功：绑定 `userId` 至会话并完成握手连接；
  - 校验失败/无有效 Access Token：拒绝握手，返回 HTTP 401 Unauthorized。

---

### 5.2 心跳保活信令 (PING / PONG)
用于保活长连接，防止中间路由或代理自动断开。
- **客户端上行 (PING)**：
```json
{
  "action": "PING"
}
```
- **服务端响应 (PONG)**：
```json
{
  "event": "PONG",
  "timestamp": "2026-10-18T11:00:00.123"
}
```

---

### 5.3 单聊发送信令与 ACK 回执 (SEND / ACK)
- **客户端上行发送消息 (SEND)**：
```json
{
  "action": "SEND",
  "clientMsgId": "c_20261018_1001",
  "receiverId": "u_teacher_1",
  "content": "周老师您好，移动端与后端已通过 WebSocket 联调成功！",
  "msgType": "TEXT",
  "fileName": null,
  "fileSize": null
}
```
- **服务端下行确认回执 (ACK)**：
  服务端完成入库、会话更新及 `afterCommit` 分发注册后，向来源连接回复权威确认（含 `pairKey` 与会话内递增 `seq`）：
```json
{
  "event": "ACK",
  "clientMsgId": "c_20261018_1001",
  "id": "m_a1b2c3d4e5f6...",
  "pairKey": "u_student_1:u_teacher_1",
  "seq": 5,
  "status": "SUCCESS",
  "timestamp": "2026-10-18T11:00:05.456"
}
```
> 事务提交后，服务端同时向接收方全部在线设备与发送方**其他**在线设备推送 `MESSAGE`（来源 WS 连接不重复推送 echo）。`ERROR` 包统一脱敏为 `{ "event": "ERROR", "code": 400|500, "clientMsgId": "...", "message": "..." }`。

---

### 5.4 实时新消息推达 (MESSAGE)
当用户 A 向用户 B 发送消息，且用户 B 当前在线时，网关将主动推送此事件至用户 B 的连接：
- **服务端下行推达 (MESSAGE)**：
```json
{
  "event": "MESSAGE",
  "id": "m_a1b2c3d4e5f6...",
  "clientMsgId": "c_20261018_1001",
  "receiverId": "u_teacher_1",
  "content": "周老师您好，移动端与后端已通过 WebSocket 联调成功！",
  "msgType": "TEXT",
  "fileName": null,
  "fileSize": null,
  "timestamp": "2026-10-18T11:00:05.456",
  "data": {
    "id": "m_a1b2c3d4e5f6...",
    "clientMsgId": "c_20261018_1001",
    "senderId": "u_student_1",
    "receiverId": "u_teacher_1",
    "content": "周老师您好，移动端与后端已通过 WebSocket 联调成功！",
    "msgType": "TEXT",
    "isRead": false,
    "timestamp": "2026-10-18T11:00:05.456"
  }
}
```

---

### 5.5 已读反馈与回执 (READ / READ_RECEIPT)
当客户端打开聊天界面，可通过 WebSocket 信令标记已读：
- **客户端上行标已读 (READ)**：
```json
{
  "action": "READ",
  "peerId": "u_teacher_1",
  "upToSeq": 5
}
```
- **对端及本人其他设备接收已读回执 (READ_RECEIPT)**：
```json
{
  "event": "READ_RECEIPT",
  "pairKey": "u_student_1:u_teacher_1",
  "peerId": "u_student_1",
  "upToSeq": 5,
  "timestamp": "2026-10-18T11:01:00.000"
}
```

---

### 5.6 错误通知信令 (ERROR)
当客户端上行非法信令、缺失参数或目标接收方不存在时返回：
```json
{
  "event": "ERROR",
  "message": "接收方用户不存在",
  "timestamp": "2026-10-18T11:02:00.000"
}
```

---

## 六、 组织动态社区模块 (`/api/feed`)

本模块提供类似微博/动态广场的校园组织技术动态与生活分享能力，支持图文发布、点赞防重计数、多级评论，以及教师对违规动态的删除管理。

### 6.1 分页获取动态列表 (广场流 / 成员专属动态流)
- **请求方式**：`GET`
- **请求路径**：`/api/feed/posts`
- **安全要求**：需要 Bearer Token (用于判断当前用户的 `isLiked` 状态)
- **查询参数**：
  | 参数名 | 类型 | 必填 | 默认值 | 说明 |
  | :--- | :--- | :--- | :--- | :--- |
  | `page` | `int` | 否 | 1 | 页码，从 1 开始 |
  | `size` | `int` | 否 | 20 | 每页条数 (建议 10~50) |
  | `authorId` | `string` | 否 | 无 | 按指定作者筛选 (用于穿透查看某位学生所发全部动态) |
- **列表排序规则**：置顶动态优先，多条置顶动态按置顶时间倒序；普通动态按发布时间倒序；分页后仍保持该全局顺序。
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "records": [
      {
        "id": "post_1",
        "authorId": "u_student_1",
        "authorName": "李云泽",
        "authorGender": 1,
        "authorRole": "STUDENT",
        "authorDepartmentLead": false,
        "department": "WeRun",
        "content": "【WeRun Studio 进展】全新登录注册与即时通讯模块上线，严格遵守头像规范与双栏联系人架构！🚀",
        "images": [
          "https://images.unsplash.com/photo-1555066931-4365d14bab8c?auto=format&fit=crop&w=600&q=80",
          "https://images.unsplash.com/photo-1551288049-bebda4e38f71?auto=format&fit=crop&w=600&q=80"
        ],
        "likeCount": 16,
        "isLiked": true,
        "isPinned": false,
        "pinnedAt": null,
        "commentCount": 2,
        "createdAt": "2026-10-18T14:00:00"
      }
    ],
    "total": 4,
    "size": 20,
    "current": 1,
    "pages": 1
  },
  "timestamp": 1729240000000
}
```

---

### 6.2 获取指定动态详情
- **请求方式**：`GET`
- **请求路径**：`/api/feed/posts/{id}`
- **安全要求**：需要 Bearer Token
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "id": "post_1",
    "authorId": "u_student_1",
    "authorName": "李云泽",
    "authorGender": 1,
    "authorRole": "STUDENT",
    "authorDepartmentLead": false,
    "department": "WeRun",
    "content": "【WeRun Studio 进展】全新登录注册与即时通讯模块上线，严格遵守头像规范与双栏联系人架构！🚀",
    "images": [
      "https://images.unsplash.com/photo-1555066931-4365d14bab8c?auto=format&fit=crop&w=600&q=80"
    ],
    "likeCount": 16,
    "isLiked": true,
    "isPinned": false,
    "pinnedAt": null,
    "commentCount": 2,
    "createdAt": "2026-10-18T14:00:00"
  },
  "timestamp": 1729240000000
}
```

---

### 6.3 发布组织动态 (图文)
- **请求方式**：`POST`
- **请求路径**：`/api/feed/posts`
- **安全要求**：需要 Bearer Token
- **请求体格式**：`application/json`
```json
{
  "content": "【IcePhone 移动端】Flutter 架构重构阶段性验收完毕，毛玻璃导航与平滑切页已全面适配！",
  "images": [
    "https://example.com/uploads/20261018/shot1.png"
  ]
}
```
- **响应示例**：
```json
{
  "code": 200,
  "message": "动态发布成功",
  "data": {
    "id": "e0d37e28-2615-4fa4-969c-dcb9947844eb",
    "authorId": "u_student_1",
    "authorName": "李云泽",
    "authorGender": 1,
    "authorRole": "STUDENT",
    "authorDepartmentLead": false,
    "department": "WeRun",
    "content": "【IcePhone 移动端】Flutter 架构重构阶段性验收完毕，毛玻璃导航与平滑切页已全面适配！",
    "images": [
      "https://example.com/uploads/20261018/shot1.png"
    ],
    "likeCount": 0,
    "isLiked": false,
    "commentCount": 0,
    "createdAt": "2026-10-18T16:30:00"
  },
  "timestamp": 1729240000000
}
```

---

### 6.4 点赞 / 取消点赞 (原子切换)
- **请求方式**：`POST`
- **请求路径**：`/api/feed/posts/{id}/like`
- **安全要求**：需要 Bearer Token
- **说明**：单次调用自动判断当前用户是否有点赞记录。若未点赞则新增并原子累加 `likeCount`；若已点赞则删除记录并原子递减 `likeCount`。数据库采用唯一索引防止并发重复点赞。
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "isLiked": true,
    "likeCount": 17
  },
  "timestamp": 1729240000000
}
```

---

### 6.5 对动态发表评论 (支持多级评论)
- **请求方式**：`POST`
- **请求路径**：`/api/feed/posts/{id}/comments`
- **安全要求**：需要 Bearer Token
- **请求体格式**：`application/json`
```json
{
  "content": "架构分层很清晰，继续保持！",
  "parentId": null
}
```
- **响应示例**：
```json
{
  "code": 200,
  "message": "评论发表成功",
  "data": {
    "id": "cmt_9b8a7c6d5e...",
    "postId": "post_1",
    "userId": "u_teacher_1",
    "userName": "周明辉",
    "userGender": 1,
    "userRole": "管理员/教师",
    "content": "架构分层很清晰，继续保持！",
    "parentId": null,
    "createdAt": "2026-10-18T16:32:00"
  },
  "timestamp": 1729240000000
}
```

---

### 6.6 获取指定动态的评论列表
- **请求方式**：`GET`
- **请求路径**：`/api/feed/posts/{id}/comments`
- **安全要求**：需要 Bearer Token
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": [
    {
      "id": "cmt_1",
      "postId": "post_1",
      "userId": "u_teacher_1",
      "userName": "周明辉",
      "userGender": 1,
      "userRole": "管理员/教师",
      "content": "架构解耦清晰，没有冗余的花哨动画，符合学术组织质感，继续保持！",
      "parentId": null,
      "createdAt": "2026-10-18T14:20:00"
    },
    {
      "id": "cmt_2",
      "postId": "post_1",
      "userId": "u_student_2",
      "userName": "苏晓月",
      "userGender": 2,
      "userRole": "学生",
      "content": "界面很清爽，即时通讯模块反应灵敏！",
      "parentId": null,
      "createdAt": "2026-10-18T14:40:00"
    }
  ],
  "timestamp": 1729240000000
}
```

---

### 6.7 删除动态 (教师端专属权限)
- **请求方式**：`DELETE`
- **请求路径**：`/api/feed/posts/{id}`
- **安全要求**：需要 Bearer Token (必须具备 `TEACHER` 角色)
- **权限拦截说明**：若学生角色调用此接口，服务端直接拦截并返回 `403 Forbidden` (`{"code": 403, "message": "仅教师具备删除动态权限"}`)。
- **事务行为**：教师删除动态时，后台采用 `@Transactional` 事务级联物理清除关联的全部动态评论与点赞明细。
- **响应示例**：
```json
{
  "code": 200,
  "message": "动态删除成功",
  "data": null,
  "timestamp": 1729240000000
}
```

---

### 6.8 置顶 / 取消置顶动态 (教师端专属权限)

- **置顶请求**：`POST /api/feed/posts/{id}/pin`
- **取消置顶请求**：`DELETE /api/feed/posts/{id}/pin`
- **安全要求**：需要 Bearer Token，服务端以数据库 `sys_user.role` 为准校验 `TEACHER` 角色；学生调用返回 `{"code": 403, "message": "仅教师具备置顶动态权限"}`。
- **幂等规则**：
  - 已置顶动态重复置顶返回成功，不刷新原置顶时间；
  - 未置顶动态重复取消置顶返回成功。
- **数量上限**：默认最多置顶 5 条，通过 `feed.pin.max-count` 配置，超过上限返回 `{"code": 400, "message": "最多只能置顶 5 条动态"}`。
- **异常返回**：未登录 code 401；非教师 code 403；动态不存在或已删除 code 404；超过置顶数量上限 code 400。
- **并发控制**：通过 `feed_pin_guard` 单行锁串行化置顶、取消置顶和删帖事务。
- **事务行为**：删除已置顶动态时，置顶字段随动态行一并清除，置顶数量自动释放。
- **响应示例**：

```json
{
  "code": 200,
  "message": "动态置顶成功",
  "data": {
    "id": "post_4",
    "isPinned": true,
    "pinnedAt": "2026-12-16T20:45:00"
  },
  "timestamp": 1729240000000
}
```

---

## 七、 教师端数据看板模块 (`/api/stats`)

本模块为管理员/教师专属，按 `IcePhone`、`WeRun` 或全部部门汇总学生发帖和互动数据，并支持下钻和 CSV 导出。指标计算不变。

> ⚠️ **权限说明**：所有接口要求当前登录用户角色为 `TEACHER`。普通学生和部门负责人都返回业务 `code: 403`，包括列表、概览、下钻和导出。

### 7.1 获取学生月度发帖排行榜与互动明细
- **请求方式**：`GET`
- **请求路径**：`/api/stats/monthly`
- **安全要求**：需要 Bearer Token (仅教师角色)
- **查询参数**：
  | 参数名 | 类型 | 必填 | 默认值 | 说明 |
  | :--- | :--- | :--- | :--- | :--- |
  | `month` | `string` | 否 | 当前月份 (如 `2026-10`) | 统计月份，格式为 `YYYY-MM` |
  | `department` | `string` | 否 | 全部部门 | 部门筛选：`IcePhone`、`WeRun`、`全部部门`。旧方向筛选仍可查询有历史方向的账号，不扩展到整个部门 |
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": [
    {
      "userId": "u_student_1",
      "userName": "李云泽",
      "gender": 1,
      "department": "WeRun",
      "studentNo": "20230101",
      "month": "2026-10",
      "postCount": 12,
      "likeReceivedCount": 148,
      "commentReceivedCount": 42,
      "lastPostTime": "2026-10-18T14:00:00"
    },
    {
      "userId": "u_student_2",
      "userName": "苏晓月",
      "gender": 2,
      "department": "WeRun",
      "studentNo": "20230102",
      "month": "2026-10",
      "postCount": 9,
      "likeReceivedCount": 112,
      "commentReceivedCount": 28,
      "lastPostTime": "2026-10-18T11:00:00"
    }
  ],
  "timestamp": 1729240000000
}
```

---

### 7.2 获取数据看板宏观总览指标
- **请求方式**：`GET`
- **请求路径**：`/api/stats/overview`
- **安全要求**：需要 Bearer Token (仅教师角色)
- **查询参数**：
  | 参数名 | 类型 | 必填 | 默认值 | 说明 |
  | :--- | :--- | :--- | :--- | :--- |
  | `month` | `string` | 否 | 当前月份 (如 `2026-10`) | 统计月份，格式为 `YYYY-MM` |
  | `department` | `string` | 否 | 全部部门 | 部门筛选 |
- **响应示例**：
```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "month": "2026-10",
    "department": "全部部门",
    "totalPosts": 32,
    "totalLikes": 386,
    "totalComments": 94,
    "activeStudentCount": 4,
    "totalStudentCount": 4,
    "topPoster": {
      "userId": "u_student_1",
      "userName": "李云泽",
      "gender": 1,
      "department": "WeRun",
      "studentNo": "20230101",
      "month": "2026-10",
      "postCount": 12,
      "likeReceivedCount": 148,
      "commentReceivedCount": 42,
      "lastPostTime": "2026-10-18T14:00:00"
    }
  },
  "timestamp": 1729240000000
}
```

---

### 7.3 穿透查看指定学生在某月发布的全部动态详情
- **请求方式**：`GET`
- **请求路径**：`/api/stats/students/{studentId}/posts`
- **安全要求**：需要 Bearer Token (仅教师角色)
- **路径参数**：`studentId`（学生用户 ID，如 `u_student_1`）
- **查询参数**：`month`（可选，默认当前月）
- **响应示例**：返回与 `PostDTO` 完全一致的动态列表，方便前端复用动态卡片展示并支持一键删除。

---

### 7.4 导出月度学生发帖统计 CSV 报表
- **请求方式**：`GET`
- **请求路径**：`/api/stats/export`
- **安全要求**：需要 Bearer Token (仅教师角色)
- **响应特征**：
  - `Content-Type`: `text/csv; charset=UTF-8`
  - `Content-Disposition`: `attachment; filename="monthly_stats_2026-10.csv"`
  - **防乱码保障**：文件最前端内置标准 UTF-8 BOM (`\uFEFF`)，Windows 系统下使用 Microsoft Excel 或 WPS 双击打开 100% 正常显示无乱码。
- **报表包含表头**：
  ```csv
  学号,姓名,性别,所属部门,统计月份,月度发帖量,累计获赞数,累计获评数,最近发帖时间
  ```

---

## 八、 实验室协作任务模块 (`/api/tasks`)

对应《实验室协作与管理平台建设提案》**4.1 任务发起、分派与统计**。覆盖项目、独立任务、子任务分派与开放认领、执行提交、退回重提、成果审核、延期、转派、取消、重开、调整结项要求、项目结项及统计面板。

### 8.1 角色权限、时间与写入约定

1. **身份来源**：所有接口都需要 `Authorization: Bearer <JWT>`。操作者只从 JWT 对应的 `UserContext` 解析，请求体中的 `userId`、`role` 或部门均不能用于提权。
2. **管理者定义**：
   - `TEACHER` 是全局管理员，可管理任意部门的项目与任务，并查看任务统计。
   - `STUDENT` 只有在 `departmentLead=true` 时是**部门负责人**；仅能管理归属本部门（`organization`）的项目、子任务和独立任务，并且只能查看本部门统计。负责人不能管理 `合作项目`。
   - 普通成员没有管理权；可查看与本人相关的任务，并在未结项的项目中认领开放子任务。
3. **项目归属 `scope`**：
   - 项目支持 `IcePhone`、`WeRun`、`合作项目`；独立任务只支持 `IcePhone`、`WeRun`。
   - 教师创建时必须显式指定；部门负责人省略时取本部门，传入其他部门会被拒绝。
4. **时间格式**：任务截止时间等业务时间使用组织时区 `Asia/Shanghai` 的**无时区本地时间**，输入示例 `2026-12-31T18:00`，响应形如 `2026-12-31T18:00:00`。截止时间必须是未来时间。
5. **版本确认（乐观锁）**：项目结项、子任务写操作均须传 `expectedVersion`（取最近一次详情中的 `version`）。遗漏返回 `400`，过期或并发冲突返回 `409`，请重新拉取详情后再操作。`创建项目/子任务`可用 `requestId`（≤64 字符）做同一创建人的幂等重试；认领申请不需要版本号。
6. **写操作返回最新详情**：每个写接口成功后返回最新 `ProjectDetailView` 或 `TaskDetailView`，其中 `version`、`allowedActions`、`events` 等已更新，客户端应直接用它刷新界面。
7. **审计**：延期、转派、取消、退回、重开、调整结项要求、认领审批、结项等操作都要求或记录原因。管理者查看的任务详情及项目详情返回完整事件记录；普通成员只看到自己被裁剪的视图。

### 8.2 接口清单

以下路径均省略公共前缀 `/api/tasks`，全部需要 Bearer Token。

| 方法 | 路径 | 说明 | 请求体／参数 |
| :--- | :--- | :--- | :--- |
| GET | `/workspace` | 当前用户工作台；返回可见项目、独立任务、角色能力和服务器当前时间 | 无 |
| GET | `/candidates` | 当前用户可指派候选成员 | `projectId` 选填；创建项目/独立任务时留空，项目内指派时传入 |
| POST | `/projects` | 创建项目并设置参与成员 | `title, goal, deliverable, dueAt, scope?, participantIds[], requestId?` |
| GET | `/projects/{projectId}` | 项目详情；按管理者／参与者／本部门学生裁剪 | 无 |
| POST | `/projects/{projectId}/close` | 确认项目整体结项 | `expectedVersion` |
| POST | `/projects/{projectId}/tasks` | 为项目新增子任务 | `title, goal, deliverable, dueAt, assignmentMode?, assigneeId?, requiredForClose?, requestId?` |
| POST | `/standalone` | 创建独立任务并直接指派 | `title, goal, deliverable, dueAt, scope?, assigneeId, requestId?` |
| GET | `/{taskId}` | 查看子任务或独立任务详情 | 无 |
| POST | `/{taskId}/start` | 当前执行人开始任务，`TODO → IN_PROGRESS` | `expectedVersion` |
| POST | `/{taskId}/submit` | 当前执行人提交成果，进入 `REVIEW` | `summary?, link?, expectedVersion`；二者至少一项 |
| POST | `/{taskId}/review` | 管理者审核待审核成果 | `decision: APPROVE\|RETURN, comment?, expectedVersion` |
| POST | `/{taskId}/delay` | 管理者延期 | `dueAt, reason, expectedVersion` |
| POST | `/{taskId}/transfer` | 管理者转派给新的合格执行人 | `assigneeId, reason, expectedVersion` |
| POST | `/{taskId}/cancel` | 管理者取消未完成事项 | `reason, expectedVersion` |
| POST | `/{taskId}/reopen` | 管理者重开已完成的项目子任务 | `reason, expectedVersion` |
| POST | `/{taskId}/requirement` | 管理者把已取消的必需子任务调整为选做 | `reason, expectedVersion` |
| POST | `/{taskId}/claims` | 项目参与成员申请认领开放子任务 | `statement?`，请求体可省略 |
| POST | `/{taskId}/claims/{claimId}/approve` | 管理者通过认领申请 | `reason?, expectedVersion` |
| POST | `/{taskId}/claims/{claimId}/reject` | 管理者拒绝认领申请 | `reason, expectedVersion` |
| GET | `/statistics` | 任务统计面板 | `department?, taskFilter?, projectId?, from?, to?`，规则见 8.4 |

#### 请求字段补充

- **创建项目**：`title` 为项目名称（≤100 字），`goal` 为目标、`deliverable` 为交付要求；`participantIds` 至少 1 人。教师可选任意有效账号；部门负责人只能选本部门学生。
- **创建项目子任务**：`assignmentMode=ASSIGN`（缺省）直接指派，须提供 `assigneeId`，任务进入 `TODO`；`assignmentMode=CLAIM` 为开放认领，不能提供 `assigneeId`，任务进入 `UNASSIGNED`。`requiredForClose` 缺省为 `true`。教师指派项目外成员时，会在同一事务中自动把该成员加入项目；负责人只能指派本部门且已在项目中的学生。
- **创建独立任务**：必须有 `assigneeId`，不支持开放认领，不参与项目结项（`projectId=null`, `requiredForClose=false`）。教师可指派任意有效账号；负责人只能指派本部门学生。
- **提交成果**：`summary` 为成果说明，`link` 为成果资料链接，二者至少填一项、各最多 1500 字符；支持文本链接，不提供文件上传接口。每次提交生成新轮次，历史轮次保留。
- **审核**：`APPROVE` 通过，`comment` 选填；`RETURN` 退回，`comment` 必填并作为退回原因。退回后任务为 `RETURNED`，执行人可修改后重新提交。
- **延期**：新 `dueAt` 必须晚于当前时间和原截止时间，原截止时间写入审计事件的 `fromValue`，新值写入 `toValue`。
- **转派**：仅未完成且已有执行人的任务可转派；新执行人不能与当前执行人相同且须符合该部门/项目的指派范围；转派后状态回到 `TODO`，原成果和审核历史保留，但不再作为当前可审核成果。
- **取消**：原因必填；取消后不可继续执行、提交、审核或再次取消。手动取消的必需子任务会阻止结项，除非通过 `/requirement` 调整为选做，或在结项前用 `/reopen` 重开（仅项目子任务可重开）。
- **调整结项要求**：只能对已取消且仍是必需项的项目子任务操作，仅把 `requiredForClose` 改为 `false`，不恢复任务、不改变 `CANCELED` 状态。
- **认领**：仅未结项项目里的 `UNASSIGNED` 开放任务；无法确认项目管理权的参与成员可申请，管理者不能申请。申请不改任务状态或执行人；同一任务同一成员最多一条记录。通过后任务变为 `TODO` 并指派给申请人，其他 `PENDING` 申请自动变为 `CLOSED`；拒绝原因必填，拒绝只影响该条申请，任务继续保持待分派。

### 8.3 核心视图与状态机

#### 主要视图字段

- `WorkspaceView`：`serverNow`（以此校准钟表）、`canViewStats`、`canCreateWork`、`projects[]`、`standaloneTasks[]`。`projects` 项为 `ProjectSummaryView`，`standaloneTasks` 项为 `TaskSummaryView`。
- `ProjectSummaryView`：`id, title, scope, status, closed, closedAt, dueAt, createdAt, canManage, isParticipant`；`status` 为 `OPEN` 或 `CLOSED`。
- `ProjectDetailView`：在概要字段基础上增加 `goal, deliverable, createdBy(MemberView), updatedAt, version, summaryOnly, participants[], tasks[], progress{validCount,doneCount,rate}, canClose, closeBlockers[], allowedActions[], events[]`。管理者看到全部 `tasks` 和 `events`；普通参与者可能得到剪裁后的 `tasks`，`summaryOnly=true` 时只有概要。
- `TaskSummaryView`：`id, title, projectId, projectTitle, scope, status, assignmentMode, dueAt, assigneeId, assigneeName, assigneeDepartment, requiredForClose, completedAt, canceledAt, version, currentOverdue, overdueDone, myClaimStatus`。
- `TaskDetailView`：`id, title, projectId, projectTitle, scope, status, assignmentMode, goal, deliverable, dueAt, requiredForClose, assignee(MemberView或null), createdBy, createdAt, updatedAt, completedAt, canceledAt, cancelReason, version, projectClosed, currentOverdue, overdueDone, viewerRole, allowedActions[], canApplyClaim, canDecideClaims, myClaim, claims[], latestSubmission, submissions[], events[]`。注意详情中的执行人为嵌套对象 `assignee`，摘要里才是扁平的 `assigneeId/assigneeName`。
- `TaskDetailView.viewerRole`：`MANAGER`、`ASSIGNEE`、`PARTICIPANT`、`VIEWER` 之一。`claims[]` 对管理者为全部申请，对普通成员只含本人申请（曾提交过认领申请但未中选或任务已关闭的成员仍可查看本人的认领状态与原因，但不可见他人认领与执行人提交内容）；`latestSubmission` 仅当任务为 `REVIEW/RETURNED/DONE` 且查看者为管理者或执行人时给出，`submissions[]` 仅管理者与执行人可见并保留所有轮次；`events[]` 仅管理者可见。
- `SubmissionView`：`id, taskId, roundNo, submitterId, submitterName, summary, link, status(PENDING|APPROVED|RETURNED|CLOSED), submittedAt, reviewerId, reviewerName, reviewComment, reviewedAt, completedAt`。当任务在待审核状态下被转派、取消或随项目结项自动取消时，待审提交轮次自动置为 `CLOSED`。
- `ClaimView`：`id, taskId, applicant(MemberView), status(PENDING|APPROVED|REJECTED|CLOSED), statement, appliedAt, decidedBy, decidedAt, decisionReason, canDecide`。`canDecide` 表示当前查看者此刻是否有权审批该条申请，不代表申请状态。
- `EventView`：`id, taskId, projectId, eventType, actor(MemberView), fromStatus, toStatus, fromValue, toValue, reason, createdAt`。事件类型包括 `PROJECT_CREATED`、`PROJECT_CLOSED`、`TASK_CREATED`、`TASK_ASSIGNED`、`TASK_STARTED`、`TASK_SUBMITTED`、`TASK_APPROVED`、`TASK_RETURNED`、`TASK_DELAYED`、`TASK_TRANSFERRED`、`TASK_CANCELED`、`TASK_REOPENED`、`TASK_REQUIREMENT_CHANGED`、`CLAIM_APPLIED`、`CLAIM_APPROVED`、`CLAIM_REJECTED`、`CLAIM_CLOSED`。

#### 任务状态

| 状态 | 含义 |
| :--- | :--- |
| `UNASSIGNED` | 待分派：项目内开放认领的任务尚无执行人 |
| `TODO` | 待执行：已有主责人但尚未开始 |
| `IN_PROGRESS` | 进行中：执行人已开始 |
| `REVIEW` | 待审核：执行人已提交，等待管理者审核 |
| `RETURNED` | 审核退回：等待原执行人修改并重新提交；统计时归入“进行中” |
| `DONE` | 已完成：审核通过 |
| `CANCELED` | 已取消：终结状态，不视为完成 |

#### 状态流转与关键边界

```text
创建(ASSIGN) ──────────────► TODO ──start──► IN_PROGRESS ──submit──► REVIEW
创建(CLAIM) ──► UNASSIGNED                          ▲                    │
                    │ approveClaim 指派申请人         │ submit             ├─ APPROVE ─► DONE
                    └──────────────────────────────► TODO                 └─ RETURN  ─► RETURNED ──submit──► REVIEW

未完成、未取消的任务（TODO / IN_PROGRESS / RETURNED / REVIEW）
  ├─ delay（管理者）：仅修改 dueAt，状态不变
  ├─ transfer（管理者，须已有执行人）：执行人变更，状态回到 TODO
  └─ cancel（管理者）：→ CANCELED

DONE 的项目子任务 ──reopen（管理者，项目未结项）──► TODO（保留原执行人；清空当前 completedAt，历史提交和审核记录保留）
CANCELED 且 requiredForClose=true 的项目子任务 ──requirement（管理者）──► CANCELED 且 requiredForClose=false
```

- **项目结项**：只有管理者可以结项。必须先满足 `canClose=true`：至少存在一条未取消子任务，并且所有 `requiredForClose=true` 的子任务都是 `DONE`。已取消的必需子任务不能算完成，需先重开或用 `/requirement` 改为选做；已取消的选做项不会阻止结项。结项成功后项目 `status=CLOSED, closed=true` 并写入 `closedAt`；未完成的选做子任务自动取消，待审认领自动关闭，项目内所有任务停止流转。`closeBlockers[]` 给出当前阻塞原因，可直接展示。
- **`allowedActions`**：后端已按查看者和最新状态计算，前端应据此决定按钮可用性，而不是照状态自行猜测。任务动作：`START`（执行人且 TODO）、`SUBMIT`（执行人且 IN_PROGRESS/RETURNED）、`REVIEW`（管理者且 REVIEW）、`DELAY` / `CANCEL`（管理者且任务未完成未取消）、`TRANSFER`（同上且已有执行人）、`REOPEN`（管理者且项目任务 DONE、项目未结项）、`CHANGE_REQUIREMENT`（管理者且项目任务 CANCELED 且仍为必需项）、`ADD_TASK`（项目管理者且项目未结项）、`CLOSE_PROJECT`（项目管理者且 `canClose=true`）。页面仍应以接口返回的 `canApplyClaim`、`canDecide`、`canClose` 为准。
- **逾期区分**：`currentOverdue=true` 表示**当前仍未完成且已超过截止时间**（不含 DONE/CANCELED）；`overdueDone=true` 表示**完成时间晚于原截止时间**（审核通过时写入 `completedAt` 后据实计算）。两个标志互斥，延期只改 `dueAt`，不抹去审计记录。
- **零分母**：项目进度 `progress.rate` 与统计面板 `completionRate` 在有效子任务数为 0 时为 `null`，页面显示“—”，不要显示 `NaN`、`Infinity` 或 `0%`。

### 8.4 任务统计口径

`GET /api/tasks/statistics` 仅 `TEACHER` 或部门负责人可访问；普通成员返回 `403`。

| 参数 | 约定 |
| :--- | :--- |
| `department` | 教师必填，支持 `IcePhone`、`WeRun`、`合作项目`；部门负责人可省略（默认本部门），若传入其他部门则 `403` |
| `taskFilter` | `ALL`（默认，子任务+独立任务）、`STANDALONE`（仅独立任务）、`PROJECT`（仅所选项目）。 |
| `projectId` | `taskFilter=PROJECT` 时必填，且项目必须属于当前 `department`；其他模式忽略 |
| `from` / `to` | 截止时间范围，半开区间 `[from, to)`；支持 `yyyy-MM-dd` 或 `yyyy-MM-ddTHH:mm`。省略时 `from=本月1日 00:00:00`、`to=下月1日 00:00:00`。**纯日期均解析为当天 00:00:00，所以按自然日包含结束日时 `to` 要传结束日的次日**；`from >= to` 返回 `400` |

统计以任务的 **`dueAt` 归属统计范围**，按当前部门 `scope` 过滤；并按下述规则计数：

1. **有效子任务数 `validCount` = 范围内部、非 `CANCELED` 的事项总数**（包含独立任务及项目子任务，视 `taskFilter` 而定）。`unassignedCount` 是其中 `UNASSIGNED` 的数量，已包含在 `validCount` 内，不是额外一类。
2. `todoCount` = `TODO`；`inProgressCount` = `IN_PROGRESS` + `RETURNED`；`reviewCount` = `REVIEW`；`doneCount` = `DONE`。
3. **完成率 `completionRate` = `doneCount ÷ validCount`**，小数范围 0~1（前端格式化为百分比）；`validCount=0` 时返回 `null`。
4. **取消项排除**：`CANCELED` 只计入 `canceledCount`，不计入 `validCount`、各状态数、逾期数或完成率。`canceledCount` 是范围内取消项数量，不参与分母。
5. `currentOverdueCount` = 有效子任务中 `currentOverdue=true` 的个数；`overdueDoneCount` = 有效子任务中 `overdueDone=true` 的个数。两者口径不同，可同时存在；`DONE` 不进入当前逾期。
6. `items[]` 是范围内部、非取消任务的 `TaskSummaryView` 明细，排序为当前逾期优先，其次 `dueAt` 升序、创建时间升序。即使 `items` 为空，也必须依据 `validCount` 决定零分母显示。
7. 返回的 `StatisticsView` 同时回显 `department, taskFilter, projectId, projectTitle, from, to, generatedAt`，便于在页面上标明当前统计口径。

### 8.5 联调示例

创建 WeRun 项目（教师或 WeRun 负责人）：

```http
POST /api/tasks/projects
Authorization: Bearer <TOKEN>
Content-Type: application/json

{
  "title": "春季招新宣传",
  "goal": "完成线上线下宣传物料并覆盖目标新生群",
  "deliverable": "海报源文件、推文预览与渠道投放记录",
  "dueAt": "2026-12-31T18:00",
  "scope": "WeRun",
  "participantIds": ["u_student_1", "u_student_2"],
  "requestId": "project-2026-spring-recruit"
}
```

新增开放认领子任务（成功后返回 `TaskDetailView`，记下 `id` 与 `version`）：

```json
{
  "title": "设计招新海报",
  "goal": "产出主视觉与两版尺寸",
  "deliverable": "可编辑源文件与 PNG",
  "dueAt": "2026-12-24T18:00",
  "assignmentMode": "CLAIM",
  "requiredForClose": true
}
```

执行人提交成果（把版本号替换为最近一次详情值）：

```json
{
  "summary": "已完成主视觉与两种尺寸导出，源文件链接如下。",
  "link": "https://example.invalid/share/poster-demo",
  "expectedVersion": 1
}
```

管理者审核通过或退回：

```json
{ "decision": "RETURN", "comment": "请补充横版投屏尺寸后重新提交。", "expectedVersion": 2 }
```

按自然日查看 WeRun 全部项目在本月的统计（`to` 为下月第一天）：

```http
GET /api/tasks/statistics?department=WeRun&taskFilter=ALL&from=2026-12-01&to=2027-01-01
Authorization: Bearer <TOKEN>
```

```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "department": "WeRun",
    "taskFilter": "ALL",
    "validCount": 8,
    "canceledCount": 1,
    "doneCount": 5,
    "currentOverdueCount": 1,
    "overdueDoneCount": 2,
    "completionRate": 0.625,
    "items": []
  }
}
```

> 所有实体 ID 均为服务端返回的字符串，客户端不要自行构造；演示姓名、链接与日期仅用于示例。

---

## 九、 会议预约模块 (`/api/meetings`)

### 9.1 范围、权限与文本/时间规则

- **时区与时间边界**：服务端统一按 `Asia/Shanghai` 判定。
  - 创建会议：`startAt > now` 且 `endAt > startAt`。
  - 会前请假、改期、取消：仅 `now < startAt` 允许。
  - 签到窗口：`startAt <= now < endAt`（且已接受邀请、未请假）。
  - 补签申请与会后产出归档：仅 `now >= endAt` 允许（且未取消）。
- **会议范围与受邀成员**：
  - 会议 `department` 支持 `WeRun`、`IcePhone`、`实验室`（其中 `实验室` 仅 `TEACHER`/管理员可发起，允许同时邀请两部门任意学生）。
  - 部门会议严格限制只能邀请本部门学生；所有会议均不允许邀请管理员/教师或发起人自己。
- **并发与幂等**：所有写操作对会议记录加行锁（`SELECT ... FOR UPDATE`）；发起会议支持 `requestId`（最多 64 字符）幂等去重；改期使用会议自身的 `revision` 递增版本号并同步失效旧提醒（包含已请假成员）。
- **文本长度与校验（TXT-02 / TXT-03）**：
  - 服务端统一将 `CRLF` 规范为 `LF` 并拒绝非法控制字符；单行字段禁止换行。
  - `title`、`venue`：必填，最多 `100` 字。
  - `agenda`、请假原因、补签原因、退回原因、改期原因、取消原因、产出 `content`/`minutes`/`actions`：最多 `1500` 字。
- **条件必填**：
  - 补签审批 `approved=false`（退回）时，`reason` 必填且非空白。
  - 会后产出归档：`group`（组会）与 `exchange`（交流预约）必须填写 `content`；`internal`（内部集会）允许 `content` 为空，但 `content`/`minutes`/`actions` 至少填写一项。产出归档后不可覆盖。

### 9.2 接口清单

| 方法 | 路径 | 权限 | 说明 |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/meetings` | 登录用户 | 负责人看本部门与本人相关；教师看全部；学生看本人受邀 |
| `GET` | `/api/meetings/{id}` | 可见用户 | 获取会议详情（`MeetingDTO`，含 `invitees`/`output`/`logs`） |
| `POST` | `/api/meetings` | 负责人/教师 | 发起会议预约（`CreateMeetingRequest`），并发出 `MEETING_INVITED` |
| `GET` | `/api/meetings/stats` | 负责人/教师 | 部门/实验室会议统计；参数 `department`（教师支持 `ALL`/`WeRun`/`IcePhone`/`实验室`）、`from`、`to`（`yyyy-MM-dd`） |
| `GET` | `/api/meetings/members` | 负责人/教师 | 获取可邀请学生列表（不含本人及管理员/教师） |
| `POST` | `/api/meetings/{id}/respond` | 受邀学生 | `action`: `accept` / `leave`；`leave` 时 `reason` 必填且限会前 |
| `POST` | `/api/meetings/{id}/checkin` | 受邀学生 | 签到窗口内签到（幂等） |
| `POST` | `/api/meetings/{id}/makeup` | 受邀学生 | 会后申请补签（未签到且未请假） |
| `POST` | `/api/meetings/{id}/makeup/{userId}/decide` | 管理者 | 补签审批（`approved` 布尔值；退回时 `reason` 必填） |
| `POST` | `/api/meetings/{id}/reschedule` | 管理者 | 未开始会议改期，更新 `revision` 并派发 `MEETING_RESCHEDULED` |
| `POST` | `/api/meetings/{id}/cancel` | 管理者 | 未开始会议取消，撤回旧提醒并派发 `MEETING_CANCELED` |
| `POST` | `/api/meetings/{id}/output` | 管理者 | 已结束未取消会议归档产出（不可覆盖） |

### 9.3 统计口径与示例

- 取消的会议不计入 `sessions`、`finishedSessions`、出席与产出。
- 出席率 `attendanceRate = (normalCheckins + makeupCheckins) ÷ expectedAttendances`；会前请假不计应到，未回应仍计入应到；零分母返回 `null`（前端显示 `—`）。
- 应交产出 `outputRequired` 统计已结束且未取消的 `group` 与 `exchange` 场次。

```http
POST /api/meetings
Authorization: Bearer <TOKEN>
Content-Type: application/json

{
  "title": "实验室联合技术分享",
  "type": "exchange",
  "startAt": "2027-01-10T14:00:00",
  "endAt": "2027-01-10T15:30:00",
  "venue": "实验楼 B402",
  "agenda": "分享移动端与后端近期架构改进",
  "department": "实验室",
  "requestId": "meeting-20270110-lab",
  "inviteeIds": ["u_student_1", "u_student_3"]
}
```

---

## 十、 协作通知中心模块 (`/api/notifications`)

通知中心与待办模块职责分离：只承载任务、项目、会议的关键变动提醒（固定文案模板，不含会议名称/地点/敏感正文），已读不代表业务已处理。按 `eventType + objectType + objectId + objectVersion + recipientId` 幂等落库。

### 10.1 接口清单

| 方法 | 路径 | 说明 |
| :--- | :--- | :--- |
| `GET` | `/api/notifications?unreadOnly=false` | 获取当前用户的通知列表与 `unreadCount`（仅返回 `pending` 与 `read`，已失效 `revoked` 记录不展示） |
| `POST` | `/api/notifications/{id}/read` | 标记单条通知已读；他人通知返回 `403`，已失效通知返回 `400` |
| `POST` | `/api/notifications/read-all` | 批量将当前用户所有 `pending` 通知标记为 `read`，返回更新条数 `data`（不影响他人与 `revoked` 记录） |

### 10.2 事件类型与路由约定

| `eventType` | `objectType` | `route` 格式 | 移动端粗略跳转 |
| :--- | :--- | :--- | :--- |
| `MEETING_INVITED` | `MEETING` | `meeting/{id}` | 协作 · 会议 |
| `MEETING_RESCHEDULED` | `MEETING` | `meeting/{id}` | 协作 · 会议 |
| `MEETING_CANCELED` | `MEETING` | `meeting/{id}` | 协作 · 会议 |
| `PROJECT_ASSIGNED` | `PROJECT` | `project/{id}` | 协作 · 任务 |
| `TASK_ASSIGNED` | `TASK` | `task/{id}` | 协作 · 任务 |
| `TASK_REASSIGNED` | `TASK` | `task/{id}` | 协作 · 任务 |
| `TASK_DELAYED` | `TASK` | `task/{id}` | 协作 · 任务 |
| `TASK_RETURNED` | `TASK` | `task/{id}` | 协作 · 任务 |
| `TASK_CANCELED` | `TASK` | `task/{id}` | 协作 · 任务 |

> `route` 仅用于客户端定位跳转目标，不作为授权凭据；后端所有业务接口仍独立校验当前用户权限。

```json
{
  "code": 200,
  "message": "操作成功",
  "data": {
    "items": [
      {
        "id": "nt_1",
        "eventType": "TASK_RETURNED",
        "objectType": "TASK",
        "objectId": "tk_101",
        "objectVersion": 3,
        "title": "任务成果已退回",
        "body": "打开 IcePhone 查看退回说明并修改。",
        "route": "task/tk_101",
        "status": "pending",
        "readAt": null,
        "createdAt": "2027-01-05T10:20:00"
      }
    ],
    "unreadCount": 1
  }
}
```

---

## 十一、 统一待办与课表空闲时间接口 (`/api/todos`、`/api/timetable`)

### 11.1 统一待办聚合 `GET /api/todos`
- **Query 参数**：
  - `status`：`pending`（默认）/ `done`
  - `order`：`soon`（时间升序）/ `recent`（时间降序）；缺省时 `pending` 默认 `soon`、`done` 默认 `recent`
- **口径说明**：
  - 服务端一次性按当前 `UserContext` 权限聚合任务与会议待办，所有时间均为 `Asia/Shanghai` 本地时间。
  - 本人负责的 `IN_PROGRESS` 进行中任务无论是否临期/逾期，**全部纳入待办**（标签为 `进行中` / `即将到期` / `已逾期`）。
  - `done` 已处理记录从 `collab_task_event` 与 `meeting_log`（含 `归档集会记录`）推导；若当前用户已无权访问详情，仍保留记录并返回 `canOpenDetail: false`。
- **响应 `data` 字段**：`serverNow`、`userName`、`userDepartment`、`canUseTimetable`、`canViewAvailability`、`pendingCount`、`todayCount`、`doneCount`、`items[]`。

### 11.2 个人课表 `/api/timetable`
仅学生（含部门负责人）可读写个人课表，管理员/教师返回 `403`。
- `GET /api/timetable/courses?year=2026-2027`：查询本人指定学年课表。
- `POST /api/timetable/courses`：新增课程（字段：`academicYear`、`courseName`、`dayOfWeek`、`slotCode`、`weeks`、`place?`）。同学年/星期/节次/教学周重叠时返回 `400`。
- `PUT /api/timetable/courses/{id}`：编辑本人课程（排除自身后校验重叠）。
- `DELETE /api/timetable/courses/{id}`：删除本人课程。
- `GET /api/timetable/template`：下载 `.xlsx` 标准导入模板（含表头 `课程名称 | 星期 | 节次 | 周次 | 地点` 与两行样例）。
- `POST /api/timetable/import`：`multipart/form-data`（`year`、`file`）。支持 `.xlsx` 与 `.csv`（UTF-8 / GB18030），**自动识别教务系统二维矩阵课表**（如 `上午/下午/晚上 | 1-2..11-12 | 星期一..星期日`，支持单格多门课、多周段拆行、共享尾随地点、单双周，并自动忽略首行标题避免存储学号/姓名）**与标准五列表格模板**；文件 `≤ 1 MB`、`≤ 200 条`，服务端安全解析（防 XXE / Zip Bomb），任一错误或冲突整批回滚。

### 11.3 成员空闲时间汇总 `GET /api/timetable/availability`
- **可见范围**：**所有已登录成员均可访问**，并可自由切换 `scope=all|IcePhone|WeRun`；缺省时学生/负责人默认本部门，管理员/教师默认 `all`。
- **Query 参数**：`scope`、`year`（默认 `2026-2027`）、`week`（1–30，默认 `12`）。
- **脱敏要求**：仅统计拥有个人课表的学生角色（含负责人），不含管理员/教师；响应仅返回 `total`、`recorded`、`unknown` 与 7×6 时段 `cells[{ dayOfWeek, slotCode, free, busy, unknown, status }]`，**绝不返回个人课程名称、地点或成员明细**。

---

## 十二、 常用调试脚本与用例

### 8.1 cURL 快速登录与获取资料
```bash
# 1. 登录李云泽账号
curl -X POST http://localhost:8088/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"phone":"13800000001","password":"password123"}'

# 2. 查询通讯录 (需替换为实际返回的 token)
curl -X GET http://localhost:8088/api/user/contacts \
  -H "Authorization: Bearer <TOKEN>"
```

### 8.2 PowerShell 快速测试脚本
```powershell
$login = Invoke-RestMethod -Uri "http://localhost:8088/api/auth/login" -Method Post -ContentType "application/json; charset=utf-8" -Body '{"phone":"13800000001","password":"password123"}'
$token = $login.data.token
$headers = @{ "Authorization" = "Bearer $token" }

# 查询会话列表
$convs = Invoke-RestMethod -Uri "http://localhost:8088/api/chat/conversations" -Method Get -Headers $headers
$convs.data | Format-Table -Property id, unreadCount, updatedAt
```
