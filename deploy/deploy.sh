#!/bin/bash
# ============================================================
# IcePhone / WeRun Studio 阿里云轻量应用服务器一键部署与更新脚本
# ============================================================

set -e

echo ">>> [1/4] 检查 Docker 与 Docker Compose 环境..."
if ! command -v docker &> /dev/null; then
    echo "未检测到 Docker，正在自动安装 Docker..."
    curl -fsSL https://get.docker.com | bash -s docker
    systemctl enable docker
    systemctl start docker
fi

if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo "未检测到 Docker Compose，正在自动安装..."
    curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
fi

echo ">>> [2/4] 检查环境变量配置文件..."
if [ ! -f .env ]; then
    echo "未检测到 .env 文件，正在从 .env.example 自动生成..."
    cp .env.example .env
fi

echo ">>> [3/4] 创建持久化目录与权限修正..."
mkdir -p mysql/data mysql/init uploads nginx/conf.d
chmod -R 777 uploads

echo ">>> [4/4] 启动 Docker 容器组 (MySQL 8.4 + Backend + Nginx)..."
docker compose down 2>/dev/null || docker-compose down 2>/dev/null || true
docker compose build --no-cache 2>/dev/null || docker-compose build --no-cache
docker compose up -d 2>/dev/null || docker-compose up -d

echo "============================================================"
echo "🎉 部署完成！"
echo "当前运行容器列表："
docker compose ps 2>/dev/null || docker-compose ps
echo "============================================================"
echo "💡 提示："
echo "1. 请在阿里云控制台 -> 轻量应用服务器 -> 安全 -> 防火墙中开放 80、8088 端口！"
echo "2. 访问接口文档: http://<您的服务器公网IP>/swagger-ui.html"
echo "3. 移动端直接连接: http://<您的服务器公网IP>"
echo "============================================================"
