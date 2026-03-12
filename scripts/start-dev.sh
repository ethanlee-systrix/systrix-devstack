#!/bin/bash
# SYSTRIX DevStack - 脚本启动（与 .devcontainer 共用同一套 compose）
# 从仓库根目录执行: ./scripts/start-dev.sh 或 bash scripts/start-dev.sh

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

COMPOSE_BASE=".devcontainer/docker-compose.yml"
COMPOSE_GPU=".devcontainer/docker-compose.gpu.yml"

MODE="$(bash scripts/detect-gpu.sh)"

if [ "$MODE" = "gpu" ]; then
  echo "Starting SYSTRIX DevStack (GPU)"
  docker compose -f "$COMPOSE_BASE" -f "$COMPOSE_GPU" up --build
else
  echo "Starting SYSTRIX DevStack (CPU)"
  docker compose -f "$COMPOSE_BASE" up --build
fi
