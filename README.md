# Hammerhall Workspace

Готовая среда для кузниц Hammerhall: Java 25 и всё, что нужно клиенту, уже внутри образа. Кузница открывается в
контейнере — ставить Java и настраивать окружение не нужно.

## Что нужно на компьютере

* Docker: Docker Desktop (Windows с WSL2, macOS) или Docker Engine (Linux);
* редактор с поддержкой Dev Containers: VS Code с расширением Dev Containers или IntelliJ IDEA (платная, 2025.3 и
  новее; бесплатная — не проверена).

Java и git — уже внутри; клиент Hammerhall приносит обёртка кузницы. Без Docker кузница работает как прежде, с установленной Java 25.

## Как это работает

В кузнице лежит `.devcontainer/devcontainer.json` — он говорит редактору, какой образ взять. Команда «открыть в
контейнере» скачивает образ (в первый раз — несколько сотен мегабайт; дальше образ берётся с компьютера, пока его не
обновить, — «Обновить среду» ниже) и открывает кузницу внутри.
Подсказка в терминале говорит, что делать дальше: войти (`./hammerhall login`), взять задачу (`./hammerhall pull`),
отправить решение (`./hammerhall submit`).

## Открыть в редакторе

Нужен только Docker. Java, git и всё остальное — в образе.

**VS Code** с расширением Dev Containers —
[открыть этот репозиторий в контейнере](https://vscode.dev/redirect?url=vscode://ms-vscode-remote.remote-containers/cloneInVolume?url=https://github.com/Hammerhall/hammerhall-workspace).
Ссылка клонирует репозиторий в том Docker и открывает его внутри контейнера: папки на диске компьютера не появляется.
Профилей у репозитория два, VS Code спросит, какой открыть: «Hammerhall Workspace» — сам образ, «Hammerhall Hub» —
один проект на все кузницы (раздел ниже).
Для кузницы — та же ссылка с адресом кузницы.

**IntelliJ IDEA** — Remote Development → Dev Containers → New Dev Container → From VCS Project → адрес репозитория →
Build Container and Continue. Для уже склонированной папки — открыть `.devcontainer/devcontainer.json` и в поле
редактора выбрать Create Dev Container and Mount Sources.

**Кузница** открывается так же: в VS Code — ссылкой из раздела «Открыть в контейнере» её README, в IntelliJ IDEA —
её адресом. В кузнице с профилем Workspace лежит и `.idea/misc.xml`: IntelliJ IDEA сама выставляет JDK 25 и
подтягивает проект Maven, а плагины Maven скачиваются при создании контейнера. Первое открытие дольше обычного —
скачиваются образ и зависимости; проект готов, когда появилась вкладка Maven.

Тома — общие для всех кузниц и переживают пересоздание контейнера:

* `hammerhall-home` → `/home/dev/.hammerhall` — вход в Hammerhall;
* `hammerhall-m2` → `/home/dev/.m2` — кэш Maven.

**Обновить среду.** Docker сам не скачивает образ заново, если он уже есть на компьютере: перевод канала `25` до
компьютера не доходит. Свежий выпуск — `docker pull ghcr.io/hammerhall/workspace-java:25`, потом пересоздать
контейнер (VS Code — Rebuild Container; IntelliJ IDEA — удалить контейнер проекта и открыть проект снова).
Исходники, вход и кэш Maven остаются — они в томах.

**Начать заново.** Удалить контейнер проекта и том с его исходниками (Docker Desktop → Containers и Volumes) и открыть
проект снова. Тома `hammerhall-home` и `hammerhall-m2` не трогать: в них вход и кэш Maven, исходников там нет.
Незапушенное в удалённом томе пропадёт.

Выйти совсем — остановить контейнеры и удалить том входа: `docker volume rm hammerhall-home`.

Профили этого репозитория: образ — [`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json), все
кузницы — [`.devcontainer/hub/devcontainer.json`](.devcontainer/hub/devcontainer.json).

## Все кузницы в одном контейнере — «Hammerhall Hub»

Второй профиль этого репозитория — «Hammerhall Hub»: один проект на все кузницы. Открывается он пустым — сначала среда,
потом выбор. В терминале, из корня проекта:

```bash
./hammerhall login
```

Хаб покажет, что у вас куплено и до какого дня, где есть бесплатные задачи, и спросит, какие кузни скачать. Дальше:

```bash
./hammerhall open                     # тот же выбор ещё раз; без входа — только бесплатное
./hammerhall open spring-web-forge    # скачать кузню по имени; open all — все
./hammerhall pull MovCode0002         # взять задачу
./hammerhall submit MovCode0001       # сдать: кузня находится по файлу
./hammerhall                          # какие кузни открыты и справка
```

Коды задач у разных кузен повторяются. Открыто несколько — имя кузни впереди:
`./hammerhall spring-web-forge pull AucCode0002`.

Кузни лежат так же, как на hammerhall.io, — по цехам; литейные, когда появятся, — по сериям. Папка кузни зовётся так же,
как её проект на GitHub и в Maven, — в дереве проекта одно имя, без второго в скобках:

```text
workshops/
  flow/project-stream-forge/
  spring/project-spring-context-forge/
  spring/project-spring-web-forge/
  agents/project-agent-harness-forge/
foundries/
  <серия>/<литейная>/
```

Профиль кузницы — одна кузня в своём контейнере — остаётся как был.

**VS Code** —
[открыть этот репозиторий в контейнере](https://vscode.dev/redirect?url=vscode://ms-vscode-remote.remote-containers/cloneInVolume?url=https://github.com/Hammerhall/hammerhall-workspace)
и на вопрос о профиле выбрать «Hammerhall Hub». Когда контейнер готов — File → Open Workspace from File… →
`hammerhall.code-workspace`: папка на кузню, подписи вида «Spring · Spring Web Forge».

**IntelliJ IDEA** — Remote Development → Dev Containers → New Dev Container → From VCS Project → адрес этого
репозитория, путь к профилю — `.devcontainer/hub/devcontainer.json` → Build Container and Continue. Проект —
корень репозитория, кузни — его модули Maven.

Как это устроено:

* при создании контейнера кузни не скачиваются — только пишется общий проект и строка приветствия в `~/.bashrc`
  контейнера (`.devcontainer/hub/on-create.sh`);
* какие кузни умеет хаб — список [`.devcontainer/hub/repos.txt`](.devcontainer/hub/repos.txt). Уже лежащая не трогается —
  ни `pull`, ни `reset`, работа в ней остаётся как есть. Папка с прежним коротким именем (`stream-forge`) только
  переименовывается в `project-stream-forge`;
* клиент Hammerhall — один на весь хаб: скачивается первой командой в `.hammerhall/` и сверяется с опубликованной суммой;
* `pom.xml` в корне (сборщик для IntelliJ IDEA) и `hammerhall.code-workspace` (для VS Code) пишет скрипт; они, как и
  сами проекты, — в `.gitignore`. JDK 25 и Maven для IntelliJ IDEA — в `.idea/misc.xml`, он лежит в репозитории.

Заранее ничего не собирается. Зависимости скачиваются, когда кузня понадобилась: их тянет IntelliJ IDEA, а в терминале —
первый `./mvnw compile` из папки кузни. Плагины, которых ещё нет на компьютере, вкладка
Maven показывает красным: соберите кузню и нажмите Reload.

Открыли ещё одну кузню или код весь красный — вкладка Maven → Reload All Maven Projects. Пишет «Project JDK is not
defined» — Setup SDK → `temurin-25`.

В хабе — только кузни на чистой Java. Кузни, которым нужна база или брокер сообщений, открываются своим профилем.

Кузня не склонировалась (нет сети) — хаб говорит, какая. Повторить — `./hammerhall open <кузня>`: повтор дотягивает
недостающее и ничего не меняет в уже лежащем. Лишняя кузня — удалить её папку и ещё раз `bash .devcontainer/hub/prepare.sh`.

Вход лежит в томе `hammerhall-home` и общий на все кузни. `./hammerhall` работает и из папки кузни, как без хаба. Сборка —
оттуда же, её обёрткой: `cd workshops/<цех>/<кузня>`, `./mvnw compile`.

## Что в образе

* Eclipse Temurin 25 (JDK) на Ubuntu 24.04, база закреплена по digest; пакеты Ubuntu обновляются при каждой сборке —
  исправления безопасности не ждут новой базы;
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
  пользователь `dev`, Java 25 и тома;
* профиль «Hammerhall Hub»: контейнер поднимается по `.devcontainer/hub/`; кузни из списка лежат по своим путям и
  собираются своей обёрткой, повторный запуск подготовки ничего не меняет.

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
  выпуска. Назад — так же, с прежним выпуском. Перевод не трогает образ, уже скачанный на компьютер: новый образ
  приходит после `docker pull` и пересоздания контейнера («Обновить среду» выше).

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
