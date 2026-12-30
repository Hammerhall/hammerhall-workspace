#!/usr/bin/env bash
# Профиль «Hammerhall Hub»: кузницы и литейные — в одном контейнере, разложены как на hammerhall.io.
#
# Профиль зовёт скрипт после создания контейнера; из корня репозитория его зовёт и ./hammerhall open:
#     bash .devcontainer/hub/prepare.sh                     с чего начинают: строки списка с пометкой start
#     bash .devcontainer/hub/prepare.sh spring-web-forge    ещё одна кузня по имени; all — все из списка
#
# Остальное не скачивается, пока не понадобилось: редактор ждёт конца этого скрипта, а потом разбирает каждую кузню.
#
# 1. Проекты — по списку repos.txt: путь (workshops/<цех>/<кузня> или foundries/<серия>/<литейная>) и адрес открытого
#    репозитория. Папки нет — git clone; клон идёт во временную папку и только потом получает настоящее имя: оборванный
#    клон не выдаёт себя за проект. Папка уже есть — скрипт её не трогает: ни pull, ни reset, работа остаётся как есть.
#    Папка кузни с прежним коротким именем (до 30.12.2026: stream-forge) получает нынешнее — project-stream-forge:
#    только переименование, содержимое и git внутри прежние.
# 2. На все проекты сразу: сборщик Maven pom.xml (IntelliJ IDEA видит их одним проектом) и hammerhall.code-workspace
#    (VS Code — папка на проект, «Spring · Spring Web Forge») переписываются, только если содержимое изменилось.
#    Они и сами проекты — в .gitignore репозитория: повторный запуск ничего в git не меняет.
#
# Здесь ничего не собирается: человек ещё не выбрал, с какой кузни начнёт, а сборка всех — лишнее ожидание. Зависимости
# приходят, когда кузня понадобилась: их тянет IntelliJ IDEA или ./mvnw, клиент — первый запуск ./hammerhall.
# JDK 25 и Maven для IntelliJ IDEA — в файле настроек проекта из этого репозитория: он на месте с самого начала.
#
# Один проект не склонировался — остальные идут дальше; в конце сводка и код 1, чтобы редактор показал, что не всё
# готово. Ключей и токенов скрипт не читает и не пишет.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/.devcontainer/hub/repos.txt"
cd "$ROOT" || exit 1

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
marks=()
while IFS= read -r raw || [ -n "$raw" ]; do
    raw="${raw%$'\r'}"
    [ -n "${raw//[[:space:]]/}" ] || continue
    case "${raw#"${raw%%[![:space:]]*}"}" in '#'*) continue ;; esac
    read -r path url mark extra <<< "$raw"
    if [ -z "${url:-}" ] || [ -n "${extra:-}" ] || { [ -n "${mark:-}" ] && [ "$mark" != start ]; }; then
        echo "⚠ строка списка не разобрана (нужно: путь адрес, для начальных — ещё start): $raw"
        continue
    fi
    if [[ ! "$path" =~ ^(workshops|foundries)/[a-z0-9][a-z0-9-]*/[a-z0-9][a-z0-9-]*$ ]] || [[ ! "$url" =~ ^https:// ]]; then
        echo "⚠ строка списка не разобрана (путь — workshops/<цех>/<кузня> или foundries/<серия>/<литейная>, латиница; адрес — https://…): $raw"
        continue
    fi
    paths+=("$path")
    urls+=("$url")
    marks+=("${mark:-}")
done < "$LIST"

[ "${#paths[@]}" -gt 0 ] || { echo "⛔ в списке нет ни одного проекта: $LIST"; exit 1; }

# spring-web, spring-web-forge и project-spring-web-forge — одна и та же кузня.
short() { local name="${1##*/}"; printf '%s' "${name#project-}"; }
wanted=" "
for name in "$@"; do
    name="${name#project-}"
    hit=""
    for i in "${!paths[@]}"; do
        this="$(short "${paths[$i]}")"
        if [ "$name" = all ] || [ "$this" = "$name" ] || [ "$this" = "$name-forge" ]; then
            wanted+="$i "
            hit=1
        fi
    done
    if [ -z "$hit" ]; then
        echo "⛔ нет такой кузни: $name. Есть:"
        for path in "${paths[@]}"; do echo "  $(short "$path")"; done
        exit 2
    fi
done

ready=()
broken=()
later=()
for i in "${!paths[@]}"; do
    path="${paths[$i]}"
    url="${urls[$i]}"
    if [ "$#" -gt 0 ]; then
        [[ "$wanted" == *" $i "* ]] || continue
    elif [ "${marks[$i]}" != start ] && [ ! -e "$ROOT/$path" ] && ! former_of "$path" "$url" > /dev/null; then
        later+=("$(short "$path")")
        continue
    fi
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
    ready+=("$path")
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
  Сдавать — отсюда: ./hammerhall submit <файл>. Собирать — из папки кузни: cd workshops/<цех>/<кузня>, ./mvnw compile.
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

echo "=== Итог ==="
for path in "${ready[@]+"${ready[@]}"}"; do echo "✓ $path"; done
for line in "${broken[@]+"${broken[@]}"}"; do echo "✗ $line"; done
echo
if [ "$#" -gt 0 ]; then
    echo "IntelliJ IDEA: вкладка Maven → Reload All Maven Projects (или значок Maven в углу редактора)."
    echo "VS Code: кузня появится в hammerhall.code-workspace сама."
else
    echo "IntelliJ IDEA: проект — корень репозитория, кузни — модули Maven (pom.xml)."
    echo "VS Code: File → Open Workspace from File… → hammerhall.code-workspace — папка на проект."
    echo "Команды — отсюда, из корня: ./hammerhall pull <код>, ./hammerhall submit <файл>."
    if [ "${#later[@]}" -gt 0 ]; then
        echo "Ещё кузни — когда понадобятся: $(printf '%s, ' "${later[@]}" | sed 's/, $//'). Например: ./hammerhall open ${later[0]}"
    fi
    if [ "${#ready[@]}" -gt 0 ] && command -v hammerhall-welcome > /dev/null; then
        (cd "$ROOT/${ready[0]}" && hammerhall-welcome)
    fi
fi
if [ "${#broken[@]}" -gt 0 ]; then
    echo
    echo "Не всё готово. Когда причина устранена — ещё раз: bash .devcontainer/hub/prepare.sh${*:+ $*}"
    exit 1
fi
