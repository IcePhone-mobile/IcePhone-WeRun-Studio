# 登录、双 Token 与会话撤销：从一次请求讲到并发和安全边界

> 适合第一次接触鉴权、也想能在面试里讲清取舍的读者。本文对照 IcePhone / WeRun Studio 的 `feature/auth-session-lifecycle` 实现。接口字段以 [后端 API 文档](../backend/API_DOCUMENTATION.md)为准。文中以 **项目现状** 和 **可选演进** 区分已经实现的能力与行业方案。

## 阅读路线

1. [先弄懂四个词](#1-先弄懂四个词)
2. [JWT 里面有什么](#2-jwt-里面有什么)
3. [跟着一次登录走完整链路](#3-跟着一次登录走完整链路)
4. [轮换、重放与失效](#4-轮换重放与失效)
5. [并发、丢包与换号](#5-并发丢包与换号)
6. [登出、改密与长连接](#6-登出改密与长连接)
7. [安全存储与上线边界](#7-安全存储与上线边界)
8. [面试例题](#8-面试例题)
9. [源码、测试与参考规范](#9-源码测试与参考规范)

## 1. 先弄懂四个词

想象你进学校实验室：在前台证明身份后，拿到一张**短时间有效的通行证**，以及一张**只能在前台换新通行证的领证凭据**。后台还有一条记录，说明这次领证是否仍然有效。

| 词 | 通俗理解 | 在本项目里是什么 |
| --- | --- | --- |
| **Access Token（访问令牌）** | 通行证 | 调业务 API 用的 JWT，放在 `Authorization: Bearer …` 请求头。默认最长 30 分钟。 |
| **Refresh Token（刷新令牌）** | 领证凭据 | 用于刷新或退出当前会话，不用于业务 API。成功刷新一次就换新；到期点跟随本次会话。 |
| **会话（session）** | 后台的领证记录 | 一次登录或注册签发对应一条 `auth_session` 记录。一个账号可有多条会话；“当前设备”指本次登录，不是硬件唯一标识。默认从签发起最多 14 天。 |
| **撤销（revocation）** | 后台把领证记录作废 | 即使 JWT 签名是真的、`exp` 还没到，只要该会话已撤销，后续验证也不通过。 |

为什么用两种令牌？短效 Access Token 会频繁随请求发送；Refresh Token 使用频率低、用途也更窄，允许用户不必每隔半小时输入密码。**双 Token 降低风险，不消除风险**：两种令牌都是 Bearer 凭证，取得有效副本的一方通常无需再证明持有设备或设备私钥。因此仍要保护存储、传输和日志。参见 [RFC 6750：Bearer Token](https://www.rfc-editor.org/rfc/rfc6750.html)。

还有一个容易混淆的区别：**认证**回答“你是谁”，**授权**回答“你能做什么”。持有有效 Access Token 不代表能调用教师专用操作。角色等业务权限仍须由服务端检查；客户端是否显示某个按钮不是授权机制。

## 2. JWT 里面有什么

本项目使用签名型 JWT。它通常是三段用点隔开的文本：`header.payload.signature`。头部说明算法，载荷包含声明，最后一段用来验证令牌是否由可信签发方签发、内容有没有被改动。**Base64URL 是编码，不是加密**：载荷可读，不应放密码、签名密钥或不必要的个人信息。HTTPS/WSS 负责传输加密，JWT 验签不能替代它。

| 声明 | 作用 |
| --- | --- |
| `sub` | 用户 ID：这张票属于谁。 |
| `exp` | 到期时间。服务器应拒绝已过期的令牌；JWT 里的标准时间按 Unix 秒表示。 |
| `sid` | 本项目用它关联会话记录。同一次会话轮换多次，`sid` 不变。 |
| `jti` | 本项目每次签发生成新的随机令牌 ID。它不是撤销表，也不是会话 ID；轮换依据是会话表中的当前 Refresh Token 哈希。 |
| `tokenType` | `ACCESS` 或 `REFRESH`，两类入口分别验证，不能互换。 |
| `phone`、`role` | 当前 Access Token 带这两项业务声明；Refresh Token 不带。 |

**项目现状：**后端使用 `HS256`，按配置的密钥验证签名，并检查 `exp`、令牌类型以及用户和会话标识是否存在。通过之后还要查询会话状态。HTTP 拦截器将认证后的用户、角色和会话 ID 放入 `UserContext`，不从业务请求体信任这些身份字段。角色来自令牌签发时的快照，不是每次查询用户的最新角色；因此未来若增加改角色或封禁能力，必须一起设计会话失效。登录令牌升级前不带有效的会话 ID，新校验不接受它们，用户需要重新登录一次。

**面试表述：**JWT 是**凭证格式**，不是“必须无状态”的架构。本项目是“签名 JWT + 有状态会话”：验签解决真实性，查会话解决主动撤销。参见 [RFC 7519：JWT](https://www.rfc-editor.org/rfc/rfc7519.html)及 [RFC 8725：JWT 安全实践](https://www.rfc-editor.org/rfc/rfc8725.html)。

## 3. 跟着一次登录走完整链路

```text
① App → 后端：POST /api/auth/login（手机号、密码）
② 后端：验证 BCrypt 密码哈希，创建会话，签发两个 Token
③ 后端 → App：accessToken + refreshToken + expiresIn + 用户资料
④ App：把两张 Token 一起写进安全存储；请求时带 Access Token
⑤ 业务请求返回 401 → 用 Refresh Token 换一对新 Token
⑥ App 保存新的一对 Token，用新的 Access Token 重试原业务请求一次
```

### 后端记什么，客户端记什么？

- **后端 `auth_session`**：保存会话 ID、用户 ID、当前 Refresh Token 的 SHA-256 哈希、绝对到期点和撤销时间。不把 Refresh Token 原文落库；也不需要记录每一张 Access Token 的原文。对于随机、高熵的令牌，哈希用于校验持有的凭证是不是当前那张；**不要把这一做法搬去存用户密码**。本项目密码使用 BCrypt，针对的是人选密码更容易被猜测的问题。
- **客户端安全存储**：将两张令牌和刷新待定标记放进同一条记录，降低只更新一张令牌导致不配对的风险。登录手机号、用户资料缓存仍是偏好设置中的非凭证数据；手机号依然是个人信息，并不因此适合外泄。
- **存储不等于登录仍有效**：重启时恢复本地凭证，然后通过后端请求确认或刷新。网络不可用时可能显示本地缓存，不代表后端已经重新授权。

| 接口 | 使用什么凭证 | 做什么 |
| --- | --- | --- |
| `POST /api/auth/login`、`POST /api/auth/register` | 各自的登录或注册资料 | 新建会话，返回双 Token。`token` 是兼容字段，等于 `accessToken`；`expiresIn` 以秒为单位。 |
| `GET /api/user/me` 等受保护的业务接口 | Bearer Access Token | 验签、检查会话，再进入业务处理。 |
| `POST /api/auth/refresh` | 请求体 `refreshToken` | 轮换双 Token。无需有效的 Access Token，否则它一过期就无法刷新。 |
| `POST /api/auth/logout` | 请求体 `refreshToken` | 撤销会话。重复登出是幂等的，不透露凭证对应的会话是否存在。 |
| `PUT /api/user/password` | Bearer Access Token，并在请求体提供当前密码与新密码 | 修改本人密码，同时撤销该账号的全部会话。 |

**代码里的 `401` 有两层。** HTTP 状态码是 HTTP 协议层的响应状态，业务 JSON 的 `code` 是项目的应用层约定。这里认证失败可能是 `HTTP 200 + {"code":401,…}`；移动端两种 `401` 都识别。排查时只看网络面板里的 HTTP 状态会漏掉业务拒绝。当前密码错误返回业务 `400`，不会被当成 Access Token 失效。

## 4. 轮换、重放与失效

### “发新票”不等于“旧票作废”

旧实现只在剩余有效期不足一半时换发 Refresh Token，**换发后旧票没有被服务端作废**。假如旧票已有副本，本机退出只会删自己手里的凭证；副本仍可能在过期前换取有效 Access Token。服务端也没有当前票的记录，不能依据复用行为区分新旧票。

当前实现改为每次成功刷新都轮换。假设 `R0`、`R1` 是同一会话先后收到的两张 Refresh Token：

```text
登录：数据库当前哈希 = H(R0)
刷新 R0：验签和类型 → 锁住会话行 → 对上 H(R0) → 写入 H(R1) → 返回 R1
再次提交 R0：票的签名、类型和期限仍合法，但 H(R0) ≠ 当前哈希 → 撤销整个会话
此后：R1 不能换票；同一 sid 的 Access Token 也无法通过新的业务鉴权
```

两个细节：

1. **先验票，再决定是否撤销。** 随机字符串、错误类型或已过期的令牌不会走到哈希不匹配的撤销分支。重复使用分支针对仍能通过令牌验证、且属于有效会话的非当前票。它并不能证明谁偷了令牌。若仅有一方使用当前票而没有出现复用，轮换也不会自动发现泄露。
2. **读、比对、写需要串行化。** 数据库对该 `sid` 的会话行 `SELECT … FOR UPDATE`，事务内完成轮换或撤销。同一张票并发提交，两次不会都换票成功；后到的请求会发现旧票并撤销会话。因此先返回 `200` 的那一对票也可能随后不能使用。重放分支在事务方法里正常返回，让撤销先提交，再由上层返回业务 `401`，避免抛异常时把撤销一起回滚。

### 30 分钟和 14 天是两只钟

- Access Token 默认有效 **30 分钟**。正常刷新不会立刻逐张作废同一会话里此前签发的 Access Token；它们仍受各自 `exp` 和会话状态约束。
- 会话默认从创建时起绝对有效 **14 天**，不是“连续 14 天没用才过期”。例如第 13 天刷新，新的 Refresh Token 仍于第 14 天同一时刻到期；如果只剩 5 分钟，新 Access Token 也最多只活 5 分钟。
- 会话撤销、绝对到期和物理清理是不同的事。即使过期记录还没被定时任务删除，鉴权和刷新也会判定它无效。当前清理默认约每小时运行一次。

轮换与复用检测借鉴 [RFC 9700 §4.14](https://www.rfc-editor.org/rfc/rfc9700.html#section-4.14)。该文是 **OAuth 2.0 安全最佳当前实践**；本项目是自有 App 的一方认证接口，借鉴思路不等于实现了完整 OAuth 2.0、OIDC 或标准 token revocation 端点。

## 5. 并发、丢包与换号

### 三个页面同时收到 401，为什么不能各刷各的？

假设消息、动态、通讯录请求都带了旧 Access Token。第一个收到 `401` 的请求发起刷新，其他请求共享同一个刷新 `Future`。要特别处理**迟到的 401**：如果请求 B 发出时用旧票，但收到错误时 A 已刷新完，直接拿现有新 Access Token 重试即可，不应再刷新。`ApiClient` 用发送时的令牌快照判断这种情况。业务请求最多自动重试一次，不循环；普通 JSON 请求和文件上传走同一套认证逻辑。

这里也有两种含义不同的“重放”：客户端用新凭证**重试原业务请求**是正常恢复；再次提交**已消费的 Refresh Token**会触发防护。项目的 `401` 鉴权通常早于业务处理，但不要把这条规则推广到超时或任意失败后重发写请求。若响应丢失，不知道服务端是否已经写入，应由业务幂等键等方式处理，不能把刷新机制当作通用幂等机制。

### 服务器换票成功，但手机没收到怎么办？

超时只说明客户端没拿到确认。可能请求从未到达，也可能后端已经把 `R0` 换成了 `R1`，但响应在途中丢了；普通超时和 `5xx` 不能证明是哪一种。

**项目现状：**发刷新请求前，先持久化 `refreshPending = true`。只有拿到并成功保存新的一对 Token，才会清掉标记。遇到超时、`5xx` 或异常响应时不直接清登录态，也**不会用同一张旧 Refresh Token 再试**；App 重启也不会绕过标记。若服务端明确返回凭证失效的 `401`，客户端清除凭证并通知界面。若标记一直无法解除、业务又确实需要刷新，用户需退出并重新登录。这是用一定的恢复体验换取严格的单次使用语义，不是“保证网络恢复后自动续签”。

**可选演进：**若产品需要在丢响应后无感恢复，可以专门设计「同一次轮换的安全重试协议」。必须明确如何识别同一个客户端操作、如何限制窗口和重复响应、如何保留对真正复用的检测；简单地让旧票在几秒内随便再用一次，会改变安全边界。目前没有实现这类宽限机制。

### 等刷新时退出，再登录另一个账号，会发生什么？

请求发出时记住本地**会话代次**。退出、失效或开始新会话时改变代次，旧请求即使迟到也不能覆盖新会话；凭证写入和删除还通过队列串行执行。两者各解决一个问题：代次判断“结果是不是属于现在这个账号的会话”，队列判断“设备上先做哪一次写入或删除”。这不是后端 `sid`，也不是跨进程的分布式锁。

## 6. 登出、改密与长连接

| 情形 | 服务端行为 | 用户侧能看到什么 |
| --- | --- | --- |
| 正常登出 | 根据有效 Refresh Token 的会话撤销当前 `sid`，不要求它仍是当前轮换票。其他 `sid` 不受影响。 | App 清本地凭证、断开本机聊天连接；即使 Access Token 过期，也能请求登出。 |
| 离线登出或请求超时 | 客户端不能确认服务端是否已执行撤销。 | 本机仍退出，提示未确认服务端撤销；不能据此承诺远端旧凭证已失效。 |
| 「我的 → 重置密码」 | 验证本人当前密码，保存新密码的 BCrypt 哈希，在同一事务撤销此账号所有会话；不影响其他账号。 | 成功后回登录页，用新密码重新登录。当前密码错误或新密码不合规则，不改密、不撤销会话。 |
| Refresh Token 复用触发撤销 | 仅撤销该 `sid`，不是全账号封禁。 | 该会话的访问与刷新请求无法再通过验证；其他会话继续有效。 |

本人改密需要已登录且知道当前密码，新密码与确认值在 App 内核对。后端新密码规则为至少 12 字符、不能超过 72 个 UTF-8 字节，而且不能与当前密码相同。**字符数不是字节数**，多字节输入不能仅靠界面长度判断。登录页只有「若忘记密码，请联系管理员重置」提示，**此分支没有管理员重置、忘记密码找回或账号封禁流程**。

**WebSocket 不能只验证握手。** 握手要求有效 `ACCESS`；服务端记录该票的到期时间与 `sid`，后续在消息处理和推送等路径重新检查。过期或撤销后，在下一次相关检查时拒绝操作并以 `1008` 关闭连接；没有对所有实例上的空闲连接做即时广播踢线。已经进入业务处理的请求也不会因之后撤销而自动回滚。App 原生端用 `Authorization` 头握手；浏览器兼容路径仍可用 URL 查询参数，这部分还有日志暴露风险。HTTP 刷新也不自动给已建立的 WebSocket 换票；重连时才用最新 Access Token。

## 7. 安全存储与上线边界

| 场景 | 项目已经做了什么 | 还需要注意什么 |
| --- | --- | --- |
| **手机持久化** | 使用 `flutter_secure_storage` 的 Android Keystore 支撑存储与 iOS 设备专属 Keychain；App 启动清除旧版 `SharedPreferences` 的 Token 键，不迁移已不兼容的旧票。 | 没有直接使用已弃用的 `EncryptedSharedPreferences` API。安全存储不是绝对保险箱：设备或 App 进程被攻破时，使用中的凭证仍有风险。平台真机、系统升级与备份恢复需要实测，不能用 Dart mock 测试代替。 |
| **传输和日志** | 原生 WebSocket 已用认证头；主配置要求提供签名密钥，本地 `dev` 有开发默认值。 | 线上使用 HTTPS/WSS、避免默认密钥，日志和监控要脱敏：不记录 `Authorization`、认证请求体、含 Token 的 URL。即使 HTTPS 加密了传输，TLS 终止的代理仍可能看到 URL。浏览器握手可考虑短时、一次性票据；当前没有。 |
| **Web 持久化** | 项目的平台依赖提供 Web 后端，并未给浏览器引入原生 Keychain，也没有 HttpOnly Cookie 认证。 | 不要把手机安全存储的结论套到浏览器；同源脚本执行风险（如 XSS）与浏览器会话架构需要另行评估。 |
| **服务器性能和一致性** | 验签后按会话 ID 检查数据库；刷新用同一会话行锁串行化，各服务实例以同一会话库为准。 | 主动撤销不是免费的：HTTP 和聊天鉴权会产生数据库读取，大规模用量下要测压力。若引入缓存，要先定义撤销传播上限、缓存失效和数据库故障时怎么拒绝或降级，而不是承诺“加缓存后仍立即生效”。 |
| **密钥、会话治理** | 使用会话级和改密后的账号级撤销。 | 签名密钥轮换、多服务的 `iss`/`aud` 隔离、认证接口限流/异常告警、设备会话管理、发送方绑定令牌是可能的演进方向，不是本项目已交付的功能。密钥应通过部署环境或密钥管理注入，避免写入源码与日志。 |

安全存储可参考 [Android Keystore](https://developer.android.com/privacy-and-security/keystore)、[EncryptedSharedPreferences API](https://developer.android.com/reference/androidx/security/crypto/EncryptedSharedPreferences)、[Apple Keychain Services](https://developer.apple.com/documentation/security/keychain-services)与 [`flutter_secure_storage` 使用说明](https://pub.dev/packages/flutter_secure_storage)。会话失效与日志保护可参考 [OWASP Session Management Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html)；本人改密时要求当前密码可参考 [OWASP Authentication Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html)。

## 8. 面试例题

建议先遮住参考答案，按 **定义 → 场景 → 取舍** 三步作答。不要背“JWT 无状态”“刷新一定安全”之类脱离上下文的结论。

### 基础：能讲清概念

**1. 为什么不能把 JWT 签名说成加密？**

参考答案：签名保证内容没有被篡改且来自可信签发方，不隐藏内容。载荷的 Base64URL 可以解码；不应放密码或秘密，也不能用签名替代 HTTPS。

**2. 为什么不只签发一张 14 天有效的 Access Token？**

参考答案：那张票会跟着每个业务请求发送，一旦暴露便有较长使用窗口。短效 Access Token 缩小窗口；Refresh Token 放到专门入口并施加轮换与会话撤销。两张都可能泄露，双 Token 不等于双因素认证。

**3. `sid`、`jti` 和 `exp` 分别解决什么？**

参考答案：`sid` 关联一次登录，可在多次签发间保持不变；`jti` 区分每张票；`exp` 决定这张票最晚何时可用。真正提前拒绝的是会话表的状态检查，不是 JWT 里出现了 `jti`。

### 场景：能推演边界

**4. 一张 Access Token 还有 20 分钟过期，用户已登出，为什么请求会失败？纯无状态 JWT 能做到吗？**

参考答案：登出把 `sid` 标为撤销，下一次认证即使验签成功也通不过会话检查。纯无状态校验只有签名和时间，不能知道单个会话刚刚被撤销；要提前撤销，就需要会话状态、拒绝名单等额外机制，或把窗口限制在短有效期内。

**5. A、B 两个业务请求带旧 Access Token，B 的 `401` 比 A 的刷新响应来得还晚。B 应该怎么做？**

参考答案：对比 B 发送时的令牌和目前的令牌。如果同一会话已换票，直接用新 Access Token 重试 B 一次；如果还在刷新，等待同一个 Future。如果期间换号，则丢弃 B 的结果，不能用新账号重放旧请求。

**6. 同一张 Refresh Token 并发提交两次，为什么一次成功也可能最终两个请求都用不了？**

参考答案：第一次持会话行锁，轮换后提交；第二次获取锁发现当前哈希变了，便撤销整个会话。第一次的 HTTP 成功只说明当时完成了换票，新票不保证在撤销之后仍有效。服务端不能仅凭两次请求判定是攻击还是客户端并发。

**7. 刷新接口响应超时，能否直接再发一次相同 Refresh Token？**

参考答案：不能假定第一次没执行。后端可能已提交轮换，重发会触发会话撤销。当前方案在发送前持久化待定标记，不重发旧票；无法恢复时重新登录。若要提供安全重试，要单独设计并验证重试识别与复用检测边界。

**8. 改密、登出和账号封禁有什么不同？**

参考答案：登出撤销当前设备会话；本人改密校验原密码，更新哈希并撤销该账号所有会话。账号封禁是持续的账号状态，除了撤销旧会话，还须阻止之后登录和刷新；本项目目前没实现封禁。离线登出也不能保证后端已撤销。

### 设计：能说出成本和验证方式

**9. HTTP 已支持撤销，为什么还要修改 WebSocket？**

参考答案：WebSocket 握手后没有逐条重新走 HTTP 拦截器。只有握手验签，连接就可能在票过期或撤销后继续工作。项目在消息与推送相关路径重新查状态，失效时关连接；若产品要求立即使所有空闲连接断开，还要跨实例传播撤销事件并管理连接索引。

**10. 每次业务请求查会话表太慢，用 Redis 缓存 5 分钟可以吗？**

参考答案：先问业务是否允许“撤销后还可能被缓存放行 5 分钟”。若不允许，就需要同步失效、在线查询或另行定义可接受的一致性与故障行为。用压力测试看查询量、P95 延迟及刷新锁等待，再用跨实例撤销测试验证传播窗口；不能只以缓存命中率评价设计。

**11. 你会怎么测试这套方案，而不是只测“登录能成功”？**

参考答案：至少覆盖 Access/Refresh 类型不能互换、正常轮换与旧票复用、并发刷新、迟到的 `401`、丢响应后重启、退出与换号竞态、改密后的多设备撤销、WebSocket 存量连接，以及各平台安全存储与代理日志脱敏。分别用单元测试验证分支、真实数据库验证事务与隔离、真机验证平台存储；写明没测到的环境。

## 9. 源码、测试与参考规范

| 想追哪条链 | 从哪里看 |
| --- | --- |
| 签发、类型校验、HTTP 鉴权 | [`JwtUtils`](../backend/src/main/java/com/werun/icephone/common/security/JwtUtils.java)、[`JwtInterceptor`](../backend/src/main/java/com/werun/icephone/common/security/JwtInterceptor.java) |
| 会话建表、刷新加锁、撤销 | [`V2__add_auth_session.sql`](../backend/src/main/resources/db/migration/V2__add_auth_session.sql)、[`AuthSessionMapper`](../backend/src/main/java/com/werun/icephone/mapper/AuthSessionMapper.java)、[`AuthSessionService`](../backend/src/main/java/com/werun/icephone/service/AuthSessionService.java) |
| 登录、改密与会话切换 | [`AuthServiceImpl`](../backend/src/main/java/com/werun/icephone/service/impl/AuthServiceImpl.java)、[`UserServiceImpl`](../backend/src/main/java/com/werun/icephone/service/impl/UserServiceImpl.java)、[`HttpAuthRepository`](../mobile/lib/data/repositories/http/http_auth_repository.dart) |
| 客户端刷新、凭证恢复与旧键清理 | [`ApiClient`](../mobile/lib/core/network/api_client.dart)、[`SessionTokenStore`](../mobile/lib/core/storage/session_token_store.dart)、[`AppPreferences`](../mobile/lib/core/storage/app_preferences.dart)、[`main.dart`](../mobile/lib/main.dart) |
| 聊天长连接鉴权 | [`JwtHandshakeInterceptor`](../backend/src/main/java/com/werun/icephone/websocket/JwtHandshakeInterceptor.java)、[`WebSocketSessionManager`](../backend/src/main/java/com/werun/icephone/websocket/WebSocketSessionManager.java)、[`HttpChatRepository`](../mobile/lib/data/repositories/http/http_chat_repository.dart) |
| 能复现的验证 | [`AuthSessionControllerTest`](../backend/src/test/java/com/werun/icephone/controller/AuthSessionControllerTest.java)、[`ChatWebSocketIntegrationTest`](../backend/src/test/java/com/werun/icephone/websocket/ChatWebSocketIntegrationTest.java)、[`api_client_session_test.dart`](../mobile/test/core/api_client_session_test.dart)、[`dual_token_storage_test.dart`](../mobile/test/core/dual_token_storage_test.dart) |

标准层级也要分清：[RFC 7519](https://www.rfc-editor.org/rfc/rfc7519.html)描述 **JWT 格式**；[RFC 6750](https://www.rfc-editor.org/rfc/rfc6750.html)约定 **Bearer 用法**；[RFC 9700](https://www.rfc-editor.org/rfc/rfc9700.html)讨论 **OAuth 2.0 安全最佳实践**；[RFC 7009](https://www.rfc-editor.org/rfc/rfc7009.html)定义 **OAuth 2.0 令牌撤销协议**。本项目的路由、JSON `code`、固定 14 天窗口和丢包后不重试策略是本地契约，不是这些标准强制要求的数值或接口形状。
