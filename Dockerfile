# syntax=docker/dockerfile:1
# Hammerhall Workspace — среда для кузниц: Java 25, git, curl, пользователь dev.
# База закреплена по digest; новую базу приносит пакет владельца: digest сверяется с Docker Hub.
FROM eclipse-temurin:25-jdk-noble@sha256:e1a6ad3d4280bd8c0e501c240b51c85534caf2322a2ae9156fc64ed263f3892f

LABEL org.opencontainers.image.title="Hammerhall Workspace" \
      org.opencontainers.image.description="Java 25 и всё нужное для кузниц Hammerhall" \
      org.opencontainers.image.source="https://github.com/Hammerhall/hammerhall-workspace" \
      org.opencontainers.image.licenses="Apache-2.0"

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# Версии пакетов не закреплены, пакеты базы обновляются при каждой сборке: исправления безопасности Ubuntu
# приходят с пересборкой, не дожидаясь новой базы на Docker Hub.
# hadolint ignore=DL3008
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get upgrade -y \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip \
 && rm -rf /var/lib/apt/lists/*

# В Ubuntu 24.04 уже есть пользователь ubuntu с uid 1000. Он убирается, и uid 1000 получает dev:
# так совпадают права на файлы, подключённые с компьютера.
# JDK — ещё и там, где его ищут IDE (IntelliJ IDEA, VS Code): /usr/lib/jvm/temurin-25 и ~/.jdks/temurin-25;
# JAVA_HOME — по-прежнему /opt/java/openjdk.
RUN if id ubuntu > /dev/null 2>&1; then userdel ubuntu && rm -rf /home/ubuntu; fi \
 && if getent group ubuntu > /dev/null; then groupdel ubuntu; fi \
 && groupadd --gid 1000 dev \
 && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash dev \
 && install -d -m 700 -o dev -g dev /home/dev/.hammerhall \
 && install -d -m 755 -o dev -g dev /home/dev/.m2 \
 && install -d -m 755 -o dev -g dev /home/dev/.jdks \
 && ln -s /opt/java/openjdk /home/dev/.jdks/temurin-25 \
 && chown -h dev:dev /home/dev/.jdks/temurin-25 \
 && install -d -m 755 /usr/lib/jvm \
 && ln -s /opt/java/openjdk /usr/lib/jvm/temurin-25

COPY --chmod=755 hammerhall-welcome /usr/local/bin/hammerhall-welcome

USER dev
WORKDIR /home/dev
