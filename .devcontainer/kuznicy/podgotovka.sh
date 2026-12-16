#!/usr/bin/env bash
# Профиль «Кузницы Hammerhall»: все открытые кузницы — рядом, в папке kuznicy/.
#
# Профиль зовёт скрипт после создания контейнера; повторить можно руками, из корня репозитория:
#     bash .devcontainer/kuznicy/podgotovka.sh
#
# 1. Кузницы — по списку kuznicy.txt (папка и адрес открытого репозитория). Папки kuznicy/<папка> нет — git clone;
#    клон идёт во временную папку и только потом получает настоящее имя: оборванный клон не выдаёт себя за кузницу.
#    Папка уже есть — скрипт её не трогает: ни pull, ни reset, работа ученика остаётся как есть.
# 2. В каждой кузнице списка — её же подготовка: postCreateCommand из её профиля .devcontainer/devcontainer.json
#    (клиент, плагины Maven, сборка). Подсказку «что дальше» скрипт показывает один раз, в конце.
# 3. На все кузницы сразу: сборщик Maven pom.xml (IntelliJ IDEA видит кузницы одним проектом) и
#    kuznicy.code-workspace (VS Code — папка на кузницу) переписываются, только если содержимое изменилось;
#    .idea/misc.xml (JDK 25 и Maven для IntelliJ) кладётся, только если его ещё нет — дальше файл ведёт IntelliJ.
#    Всё это и сами кузницы — в .gitignore репозитория: повторный запуск ничего в git не меняет.
#
# Одна кузница не склонировалась или не собралась — остальные идут дальше; в конце сводка и код 1,
# чтобы редактор показал, что не всё готово. Ключей и токенов скрипт не читает и не пишет.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/.devcontainer/kuznicy/kuznicy.txt"
DIR="$ROOT/kuznicy"
cd "$ROOT" || exit 1

# Кузница без своего профиля — только сборка своей обёрткой.
FALLBACK_PREP='./mvnw -B -q compile'

# Команда подготовки из профиля кузницы: строка "postCreateCommand": "…" (так её пишет профиль кузниц).
# Подсказка в конце команды отрезается — она будет одна на все кузницы.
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
    tmp="$(mktemp "$DIR/.gen.XXXXXX")" || return 1   # во временной папке kuznicy/: оборванный запуск не мусорит в корне
    cat > "$tmp"
    if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        rm -f "$tmp"
    else
        mv "$tmp" "$target"
        echo "  записан $(basename "$target")"
    fi
}

[ -f "$LIST" ] || { echo "⛔ нет списка кузниц: $LIST"; exit 1; }
mkdir -p "$DIR"

names=()
urls=()
while IFS= read -r raw || [ -n "$raw" ]; do
    raw="${raw%$'\r'}"
    [ -n "${raw//[[:space:]]/}" ] || continue
    case "${raw#"${raw%%[![:space:]]*}"}" in '#'*) continue ;; esac
    read -r name url extra <<< "$raw"
    if [ -z "${url:-}" ] || [ -n "${extra:-}" ]; then
        echo "⚠ строка списка не разобрана (нужно: папка адрес): $raw"
        continue
    fi
    if [[ ! "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || [[ ! "$url" =~ ^https:// ]]; then
        echo "⚠ строка списка не разобрана (папка — латиница, цифры, точка, дефис; адрес — https://…): $raw"
        continue
    fi
    names+=("$name")
    urls+=("$url")
done < "$LIST"

[ "${#names[@]}" -gt 0 ] || { echo "⛔ в списке нет ни одной кузницы: $LIST"; exit 1; }

ready=()
broken=()
for i in "${!names[@]}"; do
    name="${names[$i]}"
    url="${urls[$i]}"
    echo "=== $name ==="
    if [ -e "$DIR/$name" ]; then
        echo "  уже есть — не трогаю (ни pull, ни reset)"
    else
        part="$DIR/.$name.part"
        rm -rf "$part"
        if git clone --quiet "$url" "$part"; then
            mv "$part" "$DIR/$name"
            echo "  склонирована: $url"
        else
            rm -rf "$part"
            broken+=("$name — не склонировалась ($url): нет сети или репозиторий недоступен")
            continue
        fi
    fi
    if ! prep="$(prep_of "$DIR/$name")"; then
        echo "  ⚠ в кузнице нет профиля с postCreateCommand — только сборка"
        prep="$FALLBACK_PREP"
    fi
    echo "  подготовка: $prep"
    if (cd "$DIR/$name" && bash -c "$prep"); then
        ready+=("$name")
    else
        broken+=("$name — склонирована, но подготовка не прошла: cd kuznicy/$name && $prep")
    fi
done

echo "=== Сборщик кузниц ==="
modules=""
folders=""
seen=" "
for name in "${names[@]}"; do
    [ -f "$DIR/$name/pom.xml" ] || continue
    [ -n "$folders" ] && folders+=","$'\n'
    folders+="    { \"name\": \"$name\", \"path\": \"kuznicy/$name\" }"
    # Две кузницы с одним artifactId (например, кузница и её же форк) Maven в один сборщик не возьмёт.
    aid="$(grep -m 1 -o '<artifactId>[^<]*</artifactId>' "$DIR/$name/pom.xml" | sed -E 's/<\/?artifactId>//g')"
    if [ -n "$aid" ] && [[ "$seen" == *" $aid "* ]]; then
        echo "  ⚠ $name — в сборщик не вошла: artifactId $aid уже есть у другой кузницы; в VS Code она есть"
        continue
    fi
    seen+="$aid "
    modules+="        <module>kuznicy/$name</module>"$'\n'
done

write_if_changed "$ROOT/pom.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!--
  Сборщик профиля «Кузницы Hammerhall»: все кузницы контейнера — одним проектом в IntelliJ IDEA.
  Файл пишет .devcontainer/kuznicy/podgotovka.sh по списку kuznicy.txt; руками не правится, в git не идёт.
  Собирать и сдавать — из папки кузницы: cd kuznicy/<папка>, ./mvnw compile, ./hammerhall submit <файл>.
-->
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>io.hammerhall</groupId>
    <artifactId>hammerhall-kuznicy</artifactId>
    <version>1</version>
    <packaging>pom</packaging>
    <name>Кузницы Hammerhall</name>
    <modules>
${modules}    </modules>
</project>
EOF

write_if_changed "$ROOT/kuznicy.code-workspace" <<EOF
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
for name in "${ready[@]+"${ready[@]}"}"; do echo "✓ $name — готова"; done
for line in "${broken[@]+"${broken[@]}"}"; do echo "✗ $line"; done
echo
echo "IntelliJ IDEA: проект — корень репозитория, кузницы — модули Maven (pom.xml)."
echo "VS Code: File → Open Workspace from File… → kuznicy.code-workspace — папка на кузницу."
echo "Задачи и сдача — из папки кузницы: cd kuznicy/<папка>; вход ./hammerhall login — один на все кузницы."
if [ "${#ready[@]}" -gt 0 ] && command -v hammerhall-welcome > /dev/null; then
    (cd "$DIR/${ready[0]}" && hammerhall-welcome)
fi
if [ "${#broken[@]}" -gt 0 ]; then
    echo
    echo "Не всё готово. Когда причина устранена — ещё раз: bash .devcontainer/kuznicy/podgotovka.sh"
    exit 1
fi
