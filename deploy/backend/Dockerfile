# 生产级极简 JRE 17 运行时镜像 (体积仅 ~150MB，启动快，内存极省)
FROM eclipse-temurin:17-jre-alpine

LABEL maintainer="IcePhone/WeRun Studio"

WORKDIR /app

# 设置时区为上海
RUN apk add --no-cache tzdata && \
    cp /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && \
    echo "Asia/Shanghai" > /etc/timezone

# 创建持久化上传目录
RUN mkdir -p /app/uploads

# 拷贝构建好的 jar 包
COPY target/icephone-server-1.0.0-SNAPSHOT.jar app.jar

# 暴露服务端口
EXPOSE 8088

# 堆内存参数限制 (针对 2G/4G 云服务器深度调优，避免高并发 OOM)
ENV JAVA_OPTS="-Xms256m -Xmx512m -XX:+UseG1GC -Dfile.encoding=UTF-8 -Duser.timezone=Asia/Shanghai"

ENTRYPOINT ["sh", "-c", "java $JAVA_OPTS -jar app.jar"]
