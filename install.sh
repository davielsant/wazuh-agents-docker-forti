#!/usr/bin/env bash
# Installs the forti-agent command in /usr/local/bin
set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="/usr/local/bin/forti-agent"

[ "$(id -u)" -eq 0 ] || { echo "Ejecute con sudo: sudo ./install.sh"; exit 1; }

missing=()
command -v docker >/dev/null 2>&1 || missing+=("docker")
docker compose version >/dev/null 2>&1 || missing+=("docker-compose-plugin")
for c in ss flock timeout; do
  command -v "$c" >/dev/null 2>&1 || missing+=("$c")
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Faltan dependencias: ${missing[*]}"
  exit 1
fi

chmod +x "$BASE_DIR/forti-agent" "$BASE_DIR/entrypoint.sh"
mkdir -p "$BASE_DIR/instances"
ln -sf "$BASE_DIR/forti-agent" "$TARGET"
touch /var/log/forti-agent.log
chmod 640 /var/log/forti-agent.log

echo "✔ forti-agent instalado en $TARGET"
echo "Siguiente paso: sudo forti-agent init"
