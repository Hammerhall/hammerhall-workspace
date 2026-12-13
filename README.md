# Hammerhall Workspace

Готовая среда для кузниц Hammerhall: Java 25 и всё, что нужно клиенту, уже внутри образа. Кузница открывается в
контейнере — ставить Java и настраивать окружение не нужно.

## Что нужно на компьютере

* Docker: Docker Desktop (Windows с WSL2, macOS) или Docker Engine (Linux);
* редактор с поддержкой Dev Containers: VS Code с расширением Dev Containers или IntelliJ IDEA.

Java, git и клиент Hammerhall — уже внутри. Без Docker кузница работает как прежде, с установленной Java 25.

## Как это работает

В кузнице лежит `.devcontainer/devcontainer.json` — он говорит редактору, какой образ взять. Команда «открыть в
контейнере» скачивает образ (в первый раз — несколько сотен мегабайт, дальше — секунды) и открывает кузницу внутри.
Подсказка в терминале говорит, что делать дальше: войти (`./hammerhall login`), взять задачу (`./hammerhall pull`),
отправить решение (`./hammerhall submit`).

## Что в образе

* Eclipse Temurin 25 (JDK) на Ubuntu 24.04, база закреплена по digest;
* git, curl, unzip, проверка контрольных сумм;
* пользователь `dev` (uid 1000) без прав администратора;
* UTF-8 по умолчанию;
* `hammerhall-welcome` — подсказка при открытии кузницы.

## Чего в образе нет

* ключей, токенов и учётных данных — вход хранится в отдельном томе на компьютере;
* клиента Hammerhall — его версию держит обёртка кузницы и сверяет сумму при скачивании;
* тестов и эталонов задач.

## Проверки

Каждый пул-реквест и каждое изменение `main` собирает образ на amd64 и arm64 и прогоняет `tests/image.yaml`
(container-structure-test): версия Java, утилиты, пользователь и права, кириллица в пути, пустая папка входа.

Собрать и проверить у себя:

```bash
docker build --tag workspace-java:test .
container-structure-test test --image workspace-java:test --config tests/image.yaml
```

## Выпуски

Публикация в GitHub Container Registry — следующим шагом.

## Лицензия

Apache License 2.0 — см. [LICENSE](LICENSE).
