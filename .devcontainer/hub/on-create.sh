#!/usr/bin/env bash
# Профиль «Hammerhall Hub»: один раз, сразу после создания контейнера.
#
# 1. prepare.sh — сборщик Maven и рабочая область VS Code. Кузни здесь не скачиваются: какая нужна, решает человек.
# 2. Приветствие: строка в ~/.bashrc КОНТЕЙНЕРА, чтобы каждый новый терминал говорил, с чего начать. Сообщение самого
#    создания контейнера редактор показывает мельком. Вне контейнера этот файл никто не зовёт — чужой ~/.bashrc цел.
set -eu

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
bash "$ROOT/.devcontainer/hub/prepare.sh"

if ! grep -qs '# hammerhall-hub$' "$HOME/.bashrc"; then
    printf '\n[ ! -f %q ] || bash %q hello  # hammerhall-hub\n' "$ROOT/hammerhall" "$ROOT/hammerhall" >> "$HOME/.bashrc"
fi
