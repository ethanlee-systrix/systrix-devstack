#!/bin/bash
# SYSTRIX DevStack - 从 docker 目录或仓库根目录启动（与 .devcontainer 共用同一套 compose）

set -e
# 保证在仓库根目录（可从 repo 根或 docker/ 下执行）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"
if [ ! -f ".devcontainer/docker-compose.yml" ]; then
  echo "Run from SYSTRIX DevStack repo root (or docker/ directory)." >&2
  exit 1
fi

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
