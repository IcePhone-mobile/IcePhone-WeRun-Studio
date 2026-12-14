# IcePhone / WeRun Studio 阿里云轻量应用服务器一键部署指南

本目录包含完整的 Docker 容器化编排环境，支持在**阿里云轻量应用服务器（或任何 Linux 云服务器）**上一键运行全栈服务。

---

## 架构拓扑
```
客户端 (手机端 / 浏览器) 
       │ HTTP / WS
       ▼
[阿里云轻量服务器]
       ├── Nginx (端口 80，反向代理 + WebSocket Upgrade + 50M 附件上传支持)
       ├── Spring Boot 3 后端 (端口 8088，Java 17，堆内存 512M 调优防 OOM)
       └── MySQL 8.4 数据库 (端口 3306，数据卷持久化，自动建表与种子数据)
```

---

## 一、 服务器前置准备 (阿里云控制台)

1. **登录阿里云控制台**，进入您的【轻量应用服务器】详情页；
2. 点击左侧导航栏的【安全】->【防火墙】；
3. 点击【添加规则】，放行以下端口：
   - **80** (HTTP / Nginx 网关入口，必须开放)
   - **8088** (后端 Spring Boot 服务直连备用，必须开放)
   - **3306** (可选，若需本地 Navicat 远程连接数据库可开放，生产可仅内网互通)

---

## 二、 上传部署包至服务器

您可以通过常见的 SSH/SFTP 工具（如 FinalShell、MobaXterm、Xftp、VSCode SSH 等）进行上传：

1. 将项目中的 **`deploy/` 整个文件夹** 打包为 `deploy.zip` 或直接上传至服务器的 `/root/icephone-deploy` 目录下；
2. SSH 连接进入云服务器，进入该目录：
   ```bash
   cd /root/icephone-deploy/deploy
   ```

---

## 三、 执行一键自动化部署

在服务器终端中执行：
```bash
# 赋予执行权限并运行一键脚本
chmod +x deploy.sh
./deploy.sh
```

脚本将全自动完成：
1. 检测并自动安装 Docker 与 Docker Compose（若未安装）；
2. 自动根据 `.env.example` 生成环境变量；
3. 创建数据持久化目录与权限修正；
4. 启动 MySQL 8.4、执行初始建表 SQL（`01_schema.sql`）与演示数据（`02_data.sql`）；
5. 自动构建轻量 JRE 镜像并启动 Spring Boot 后端；
6. 启动 Nginx 反向代理网关。

---

## 四、 部署验证

部署完成后，在任意电脑浏览器中访问：

1. **接口文档 (Swagger 3 UI)**：
   ```
   http://<您的服务器公网IP>/swagger-ui.html
   ```
   如果看到绿色的 OpenAPI 页面，说明后端已完美启动并连接 MySQL 成功！
2. **测试登录 API**：
   ```bash
   curl -X POST http://<您的服务器公网IP>/api/auth/login \
     -H "Content-Type: application/json" \
     -d '{"phone":"13800000001","password":"123456"}'
   ```
   将返回带有 Access Token 和 Refresh Token 的 JSON 成功响应。

---

## 五、 移动端 Flutter App 连接云服务器

在移动端工程中，有以下两种方式指向您的云服务器：

### 方式 1：编译/运行指令指定（推荐，无需改动源码）
在运行或打包时追加 `--dart-define=API_URL=http://<您的服务器公网IP>`：
```bash
# 调试运行连接云服务器
flutter run --dart-define=API_URL=http://<您的服务器公网IP>

# 编译 Release APK 连接云服务器
flutter build apk --release --dart-define=API_URL=http://<您的服务器公网IP>
```

### 方式 2：修改默认配置
打开 `mobile/lib/core/network/api_client.dart`，直接将 `_resolveDefaultBaseUrl()` 的返回地址改为：
```dart
return 'http://<您的服务器公网IP>';
```

---

## 六、 常用运维命令 (在服务器 deploy 目录下)

- **查看运行状态**：`docker compose ps`
- **查看后端实时日志**：`docker compose logs -f backend`
- **查看数据库日志**：`docker compose logs -f mysql`
- **停止所有服务**：`docker compose down`
- **重启所有服务**：`docker compose restart`
