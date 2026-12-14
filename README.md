# Hammerhall Workspace

Готовая среда для кузниц Hammerhall: Java 25 и всё, что нужно клиенту, уже внутри образа. Кузница открывается в
контейнере — ставить Java и настраивать окружение не нужно.

## Что нужно на компьютере

* Docker: Docker Desktop (Windows с WSL2, macOS) или Docker Engine (Linux);
* редактор с поддержкой Dev Containers: VS Code с расширением Dev Containers или IntelliJ IDEA.

Java и git — уже внутри; клиент Hammerhall приносит обёртка кузницы. Без Docker кузница работает как прежде, с установленной Java 25.

## Как это работает

В кузнице лежит `.devcontainer/devcontainer.json` — он говорит редактору, какой образ взять. Команда «открыть в
контейнере» скачивает образ (в первый раз — несколько сотен мегабайт, дальше — секунды) и открывает кузницу внутри.
Подсказка в терминале говорит, что делать дальше: войти (`./hammerhall login`), взять задачу (`./hammerhall pull`),
отправить решение (`./hammerhall submit`).

## Открыть в редакторе

Нужен только Docker. Java, git и всё остальное — в образе.

**VS Code** с расширением Dev Containers —
[открыть этот репозиторий в контейнере](https://vscode.dev/redirect?url=vscode://ms-vscode-remote.remote-containers/cloneInVolume?url=https://github.com/Hammerhall/hammerhall-workspace).
Ссылка клонирует репозиторий в том Docker и открывает его внутри контейнера: папки на диске компьютера не появляется.
Для кузницы — та же ссылка с адресом кузницы.

**IntelliJ IDEA** — Remote Development → Dev Containers → New Dev Container → From VCS Project → адрес репозитория →
Build Container and Continue. Для уже склонированной папки — открыть `.devcontainer/devcontainer.json` и в поле
редактора выбрать Create Dev Container and Mount Sources.

Тома — общие для всех кузниц и переживают пересоздание контейнера:

* `hammerhall-home` → `/home/dev/.hammerhall` — вход в Hammerhall;
* `hammerhall-m2` → `/home/dev/.m2` — кэш Maven.

Выйти совсем — остановить контейнеры и удалить том входа: `docker volume rm hammerhall-home`.

Профиль этого репозитория — пример: [`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json).

## Что в образе

* Eclipse Temurin 25 (JDK) на Ubuntu 24.04, база закреплена по digest;
* JDK виден IDE в стандартных местах: `/usr/lib/jvm/temurin-25` и `~/.jdks/temurin-25` ведут в `/opt/java/openjdk` (`JAVA_HOME`);
* git, curl, unzip, проверка контрольных сумм;
* пользователь `dev` (uid 1000) без прав администратора;
* UTF-8 по умолчанию;
* `hammerhall-welcome` — подсказка при открытии кузницы.

## Чего в образе нет

* ключей, токенов и учётных данных — вход хранится в отдельном томе на компьютере;
* клиента Hammerhall — его версию держит обёртка кузницы и сверяет сумму при скачивании;
* тестов и эталонов задач.

## Проверки

Каждый пул-реквест и каждое изменение `main`:

* hadolint проверяет `Dockerfile`;
* образ собирается на amd64 и arm64 и проходит `tests/image.yaml` (container-structure-test): версия Java, утилиты,
  пользователь и права, кириллица в пути, пустая папка входа;
* Trivy ищет в образе уязвимости HIGH и CRITICAL, для которых уже есть исправления. До 20.12.2026 находки только
  показываются; с 20.12.2026 они останавливают сборку.
* профиль Dev Containers: контейнер поднимается по `.devcontainer/` из опубликованного образа `:25`; внутри —
  пользователь `dev`, Java 25 и тома.

Программы проверок скачиваются по закреплённой версии и сверяются по контрольной сумме.

Собрать и проверить у себя:

```bash
docker build --tag workspace-java:test .
container-structure-test test --image workspace-java:test --config tests/image.yaml
```

## Выпуски

Образ лежит в GitHub Container Registry: `ghcr.io/hammerhall/workspace-java`. Скачивается без входа.

Теги:

* `25-ГГГГММДД-sha` — выпуск. Каждое влитие в `main` после зелёных проверок публикует ровно тот образ, что прошёл
  тесты, — amd64 и arm64 под одним тегом. Дата — дата коммита (UTC), `sha` — первые 7 знаков коммита. Выпуск не
  меняется;
* `25-next` — последний выпуск, пробный канал;
* `25` — стабильный канал, на него смотрят кузницы. Переводится вручную: Actions → «Канал 25» → Run workflow → имя
  выпуска. Назад — так же, с прежним выпуском. Запущенные контейнеры перевод не трогает: новый образ приходит, когда
  контейнер пересоздаётся.

Теги с окончанием `-amd64` и `-arm64` — служебные: из них собирается выпуск.

Скачать:

```bash
docker pull ghcr.io/hammerhall/workspace-java:25
```

Каждый выпуск подписан: подпись происхождения говорит, что образ собран в этом репозитории этим workflow. Проверить:

```bash
gh attestation verify oci://ghcr.io/hammerhall/workspace-java:25 --owner Hammerhall
```

## Лицензия

Apache License 2.0 — см. [LICENSE](LICENSE).
