#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"

if [[ -n "${GODOT_BIN:-}" && -x "$GODOT_BIN" ]]; then
  exec "$GODOT_BIN" --path . "$@"
fi

for candidate in godot godot4 /tmp/opencode/godot-4.8/Godot_v4.8-stable_linux.x86_64; do
  if command -v "$candidate" >/dev/null 2>&1; then
    exec "$candidate" --path . "$@"
  elif [[ -x "$candidate" ]]; then
    exec "$candidate" --path . "$@"
  fi
done

cat >&2 <<'EOF'
Godot 4.4+ не найден.
Установи Godot 4 с https://godotengine.org/download/linux/ и запусти снова.
Или укажи путь вручную: GODOT_BIN=/путь/к/godot ./run.sh
EOF
exit 127
