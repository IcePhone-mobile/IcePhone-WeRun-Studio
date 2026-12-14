@echo off
chcp 65001 >nul
echo ============================================================
echo   IcePhone / WeRun Studio 后端打包脚本
echo ============================================================

cd ..\backend
echo [1/2] 正在执行 Maven Clean Package (跳过单元测试快速构建)...
call mvn clean package -DskipTests
if %errorlevel% neq 0 (
    echo [ERROR] Maven 构建失败，请检查编译错误！
    pause
    exit /b %errorlevel%
)

echo [2/2] 拷贝产物至 deploy/backend/target/ ...
if not exist "..\deploy\backend\target" mkdir "..\deploy\backend\target"
copy /y "target\icephone-server-1.0.0-SNAPSHOT.jar" "..\deploy\backend\target\"

echo ============================================================
echo [SUCCESS] 打包完成！可以直接将 deploy/ 目录同步至阿里云服务器。
echo ============================================================
pause
