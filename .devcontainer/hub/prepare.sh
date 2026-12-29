#!/usr/bin/env bash
# Профиль «Hammerhall Hub»: кузницы и литейные — в одном контейнере, разложены как на hammerhall.io.
#
# Профиль зовёт скрипт после создания контейнера; повторить можно руками, из корня репозитория:
#     bash .devcontainer/hub/prepare.sh
#
# 1. Проекты — по списку repos.txt: путь (workshops/<цех>/<кузня> или foundries/<серия>/<литейная>) и адрес открытого
#    репозитория. Папки нет — git clone; клон идёт во временную папку и только потом получает настоящее имя: оборванный
#    клон не выдаёт себя за проект. Папка уже есть — скрипт её не трогает: ни pull, ни reset, работа остаётся как есть.
#    Папка кузни с прежним коротким именем (до 30.12.2026: stream-forge) получает нынешнее — project-stream-forge:
#    только переименование, содержимое и git внутри прежние.
# 2. В каждом проекте — его же подготовка: postCreateCommand из его профиля .devcontainer/devcontainer.json (клиент,
#    плагины Maven, сборка). Подсказку «что дальше» скрипт показывает один раз, в конце.
# 3. На все проекты сразу: сборщик Maven pom.xml (IntelliJ IDEA видит их одним проектом) и hammerhall.code-workspace
#    (VS Code — папка на проект, «Spring · Spring Web Forge») переписываются, только если содержимое изменилось;
#    .idea/misc.xml (JDK 25 и Maven для IntelliJ) кладётся, только если его ещё нет — дальше файл ведёт IntelliJ.
#    Всё это и сами проекты — в .gitignore репозитория: повторный запуск ничего в git не меняет.
#
# Один проект не склонировался или не собрался — остальные идут дальше; в конце сводка и код 1,
# чтобы редактор показал, что не всё готово. Ключей и токенов скрипт не читает и не пишет.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/.devcontainer/hub/repos.txt"
cd "$ROOT" || exit 1

# Проект без своего профиля — только сборка своей обёрткой.
FALLBACK_PREP='./mvnw -B -q compile'

# «project-spring-web-forge» → «Spring Web Forge»: подпись папки в VS Code.
title() { printf '%s' "${1#project-}" | sed -E 's/(^|-)([a-z])/\1\u\2/g; s/-/ /g'; }

# Та же кузня под прежним коротким именем: рядом, без «project-», и склонирована с того же адреса.
former_of() {
    local dir base old
    dir="$(dirname "$1")"
    base="$(basename "$1")"
    [ "${base#project-}" != "$base" ] || return 1
    old="$dir/${base#project-}"
    [ -d "$ROOT/$old/.git" ] || return 1
    [ "$(git config --file "$ROOT/$old/.git/config" --get remote.origin.url)" = "$2" ] || return 1
    printf '%s' "$old"
}

# Команда подготовки из профиля проекта: строка "postCreateCommand": "…" (так её пишет профиль кузниц).
# Подсказка в конце команды отрезается — она будет одна на все проекты.
prep_of() {
    local file="$1/.devcontainer/devcontainer.json" line
    [ -f "$file" ] || return 1
    line="$(grep -m 1 -E '^[[:space:]]*"postCreateCommand"[[:space:]]*:[[:space:]]*"' "$file")" || return 1
    line="${line#*:}"
    line="$(printf '%s' "$line" | sed -E 's/^[[:space:]]*"//; s/"[[:space:]]*,?[[:space:]]*$//')"
    line="${line//\\\"/\"}"
    line="${line//\\\\/\\}"
    line="$(printf '%s' "$line" | sed -E 's/[[:space:]]*&&[[:space:]]*hammerhall-welcome[[:space:]]*$//')"
    [ -n "$line" ] || return 1
    printf '%s' "$line"
}

# Записать файл, только если содержимое другое: повтор не трогает даже время изменения.
write_if_changed() {
    local target="$1" tmp
    tmp="$(mktemp "${TMPDIR:-/tmp}/hub.XXXXXX")" || return 1
    cat > "$tmp"
    if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        rm -f "$tmp"
    else
        mv "$tmp" "$target"
        echo "  записан $(basename "$target")"
    fi
}

[ -f "$LIST" ] || { echo "⛔ нет списка: $LIST"; exit 1; }

paths=()
urls=()
while IFS= read -r raw || [ -n "$raw" ]; do
    raw="${raw%$'\r'}"
    [ -n "${raw//[[:space:]]/}" ] || continue
    case "${raw#"${raw%%[![:space:]]*}"}" in '#'*) continue ;; esac
    read -r path url extra <<< "$raw"
    if [ -z "${url:-}" ] || [ -n "${extra:-}" ]; then
        echo "⚠ строка списка не разобрана (нужно: путь адрес): $raw"
        continue
    fi
    if [[ ! "$path" =~ ^(workshops|foundries)/[a-z0-9][a-z0-9-]*/[a-z0-9][a-z0-9-]*$ ]] || [[ ! "$url" =~ ^https:// ]]; then
        echo "⚠ строка списка не разобрана (путь — workshops/<цех>/<кузня> или foundries/<серия>/<литейная>, латиница; адрес — https://…): $raw"
        continue
    fi
    paths+=("$path")
    urls+=("$url")
done < "$LIST"

[ "${#paths[@]}" -gt 0 ] || { echo "⛔ в списке нет ни одного проекта: $LIST"; exit 1; }

ready=()
broken=()
for i in "${!paths[@]}"; do
    path="${paths[$i]}"
    url="${urls[$i]}"
    echo "=== $path ==="
    if [ ! -e "$ROOT/$path" ] && old="$(former_of "$path" "$url")" && mv "$ROOT/$old" "$ROOT/$path"; then
        echo "  папка переименована: $old → $(basename "$path"), содержимое прежнее"
    fi
    if [ -e "$ROOT/$path" ]; then
        echo "  уже есть — не трогаю (ни pull, ни reset)"
    else
        mkdir -p "$ROOT/$(dirname "$path")"
        part="$ROOT/$(dirname "$path")/.$(basename "$path").part"
        rm -rf "$part"
        if git clone --quiet "$url" "$part"; then
            mv "$part" "$ROOT/$path"
            echo "  склонирован: $url"
        else
            rm -rf "$part"
            rmdir "$ROOT/$(dirname "$path")" 2> /dev/null || true   # пустую папку цеха не оставляем
            broken+=("$path — не склонировался ($url): нет сети или репозиторий недоступен")
            continue
        fi
    fi
    if ! prep="$(prep_of "$ROOT/$path")"; then
        echo "  ⚠ в проекте нет профиля с postCreateCommand — только сборка"
        prep="$FALLBACK_PREP"
    fi
    echo "  подготовка: $prep"
    if (cd "$ROOT/$path" && bash -c "$prep"); then
        ready+=("$path")
    else
        broken+=("$path — склонирован, но подготовка не прошла: cd $path && $prep")
    fi
done

echo "=== Сборщик ==="
modules=""
folders=""
seen=" "
for path in "${paths[@]}"; do
    [ -f "$ROOT/$path/pom.xml" ] || continue
    group="$(basename "$(dirname "$path")")"
    [ -n "$folders" ] && folders+=","$'\n'
    folders+="    { \"name\": \"$(title "$group") · $(title "$(basename "$path")")\", \"path\": \"$path\" }"
    # Два проекта с одним artifactId (например, кузница и её же форк) Maven в один сборщик не возьмёт.
    aid="$(grep -m 1 -o '<artifactId>[^<]*</artifactId>' "$ROOT/$path/pom.xml" | sed -E 's/<\/?artifactId>//g')"
    if [ -n "$aid" ] && [[ "$seen" == *" $aid "* ]]; then
        echo "  ⚠ $path — в сборщик не вошёл: artifactId $aid уже есть у другого проекта; в VS Code он есть"
        continue
    fi
    seen+="$aid "
    modules+="        <module>$path</module>"$'\n'
done

write_if_changed "$ROOT/pom.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!--
  Сборщик профиля «Hammerhall Hub»: все проекты контейнера — одним проектом в IntelliJ IDEA.
  Файл пишет .devcontainer/hub/prepare.sh по списку repos.txt; руками не правится, в git не идёт.
  Собирать и сдавать — из папки кузни: cd workshops/<цех>/<кузня>, ./mvnw compile, ./hammerhall submit <файл>.
-->
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>io.hammerhall</groupId>
    <artifactId>hammerhall-workspace</artifactId>
    <version>1</version>
    <packaging>pom</packaging>
    <name>Hammerhall Hub</name>
    <modules>
${modules}    </modules>
</project>
EOF

write_if_changed "$ROOT/hammerhall.code-workspace" <<EOF
{
  "folders": [
${folders}
  ]
}
EOF

# Форма — та же, что у кузниц: JDK «25» IntelliJ находит в образе сама, Maven — из pom.xml, без перевода строки в конце.
if [ ! -f "$ROOT/.idea/misc.xml" ]; then
    mkdir -p "$ROOT/.idea"
    # $PROJECT_DIR$ — переменная IntelliJ, а не оболочки: одинарные кавычки нарочно.
    # shellcheck disable=SC2016
    printf '%s' '<?xml version="1.0" encoding="UTF-8"?>
<project version="4">
  <component name="ExternalStorageConfigurationManager" enabled="true" />
  <component name="MavenProjectsManager">
    <option name="originalFiles">
      <list>
        <option value="$PROJECT_DIR$/pom.xml" />
      </list>
    </option>
  </component>
  <component name="ProjectRootManager" version="2" languageLevel="JDK_25" default="true" project-jdk-name="25" project-jdk-type="JavaSDK" />
</project>' > "$ROOT/.idea/misc.xml"
    echo "  записан .idea/misc.xml"
fi

echo "=== Итог ==="
for path in "${ready[@]+"${ready[@]}"}"; do echo "✓ $path — готов"; done
for line in "${broken[@]+"${broken[@]}"}"; do echo "✗ $line"; done
echo
echo "IntelliJ IDEA: проект — корень репозитория, кузни — модули Maven (pom.xml)."
echo "VS Code: File → Open Workspace from File… → hammerhall.code-workspace — папка на проект."
echo "Задачи и сдача — из папки кузни: cd workshops/<цех>/<кузня>; вход ./hammerhall login — один на все кузни."
if [ "${#ready[@]}" -gt 0 ] && command -v hammerhall-welcome > /dev/null; then
    (cd "$ROOT/${ready[0]}" && hammerhall-welcome)
fi
if [ "${#broken[@]}" -gt 0 ]; then
    echo
    echo "Не всё готово. Когда причина устранена — ещё раз: bash .devcontainer/hub/prepare.sh"
    exit 1
fi
