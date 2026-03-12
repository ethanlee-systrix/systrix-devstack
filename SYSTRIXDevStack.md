# SYSTRIX DevStack

统一开发环境：C++（Drogon）、Python（Flask / Ultralytics）、Node/PNPM，以及常用基础服务（PostgreSQL、Redis、Qdrant、MinIO、MySQL 等），支持 **VS Code Dev Containers** 与 **脚本启动**，并可按本机是否有 GPU 自动选择 CPU/GPU 镜像。

---

## 环境概览

| 组件 | 说明 |
|------|------|
| **开发容器** | Ubuntu 22.04 + Miniconda (Python 3.10 `ai` 环境) + vcpkg/Drogon + Node/PNPM |
| **默认服务** | PostgreSQL 16（端口 5432） |
| **可选服务** | Redis、Qdrant、MinIO、MySQL（在 `.devcontainer/docker-compose.yml` 中按需取消注释） |
| **端口** | 5000（Flask）、8000（Drogon）、5432（PostgreSQL）等 |

---

## 前置要求

- [Docker](https://docs.docker.com/get-docker/)（含 Docker Compose V2）
- **GPU 模式**：NVIDIA 显卡 + [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)

---

## 使用方式

### 方式一：VS Code Dev Containers（推荐）

1. 安装扩展 [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)。
2. 在 VS Code 中打开本仓库根目录。
3. 命令面板（`F1`）→ **“Dev Containers: Reopen in Container”**。

此时会使用 `.devcontainer/docker-compose.yml`，**默认构建并进入 CPU 版开发容器**，并启动 Postgres 等已启用的服务。工作目录挂载为容器内 `/workspace`。

### 方式二：脚本启动（支持 CPU/GPU 切换）

在**仓库根目录**执行：

```bash
./scripts/start-dev.sh
```

或在 `docker/` 目录下执行：

```bash
./start.sh
```

脚本会：

- 调用 `scripts/detect-gpu.sh` 检测本机是否有 `nvidia-smi`；
- **有 GPU**：使用 `.devcontainer/docker-compose.yml` + `.devcontainer/docker-compose.gpu.yml` 构建并启动 **GPU 镜像**（NVIDIA 运行时）；
- **无 GPU**：仅使用 `docker-compose.yml` 构建并启动 **CPU 镜像**。

与 VS Code 使用同一套 compose 配置，保证行为一致。

---

## CPU / GPU 与 Dockerfile 复用

- **单一 Dockerfile**：`docker/Dockerfile`，通过构建参数 `BASE_IMAGE` 区分基础镜像：
  - CPU：`ubuntu:22.04`（默认）
  - GPU：`nvidia/cuda:12.1.0-base-ubuntu22.04`（由 `docker-compose.gpu.yml` 传入）
- **Compose**：
  - 默认：`docker-compose.yml` → 构建 `systrix-devstack-dev:cpu`；
  - GPU：叠加 `docker-compose.gpu.yml` → 构建 `systrix-devstack-dev:gpu` 并启用 GPU 预留。

---

## AI / Python 依赖管理

- 所有 AI 与 Web 相关 Python 依赖集中在 **`requirements-ai.txt`**（numpy、opencv、onnxruntime、ultralytics、flask、flask-socketio 等）。
- Docker 构建时在 conda 环境 `ai` 中执行：`pip install -r requirements-ai.txt`。
- 本地若使用相同环境，可直接：`pip install -r requirements-ai.txt`。

---

## 模板与常用命令

| 模板 | 说明 | 示例命令 |
|------|------|----------|
| **Flask** | WebSocket + HTTP | `python templates/flask/app.py`（端口 5000） |
| **Vision (YOLO)** | Ultralytics 检测 | `conda run -n ai python templates/vision/yolo_test.py` |
| **Drogon** | C++ HTTP 服务 | 在 `templates/drogon` 下执行 CMake 配置与编译，运行后监听 8000 |

容器内默认已激活 conda 环境 `ai`（若未激活可执行 `conda activate ai`）。

---

## 可选服务

在 `.devcontainer/docker-compose.yml` 中，Redis、Qdrant、MinIO、MySQL 等以注释形式保留。按需取消对应服务及 `volumes` 的注释，并执行一次 Rebuild / `docker compose up --build` 即可。

---

## 目录结构摘要

```
.devcontainer/           # VS Code Dev Containers 配置
  docker-compose.yml     # 主编排（默认 CPU）
  docker-compose.gpu.yml # GPU 覆盖（与脚本启动共用）
  devcontainer.json
docker/
  Dockerfile             # 统一镜像（ARG BASE_IMAGE）
  start.sh               # 脚本启动入口之一
scripts/
  start-dev.sh           # 脚本启动入口（推荐）
  detect-gpu.sh          # 检测是否使用 GPU
templates/
  flask/                 # Flask 示例
  vision/                # YOLO 示例
  drogon/                # Drogon C++ 示例
requirements-ai.txt      # AI/Python 依赖清单
```

---

## 常见问题

- **国内构建慢 / apt 502**：已在 Dockerfile 中通过 `UBUNTU_MIRROR` 使用阿里云镜像，如需可修改 `.devcontainer/docker-compose.yml` 中 `args.UBUNTU_MIRROR`。
- **VS Code 始终是 CPU**：Dev Containers 只加载 `docker-compose.yml`，不加载 `docker-compose.gpu.yml`，因此默认即为 CPU；GPU 通过脚本 `start-dev.sh` / `docker/start.sh` 使用。
- **脚本提示找不到 docker compose**：请使用 Docker Compose V2（`docker compose`），或本机安装 `docker-compose` 后把脚本中的 `docker compose` 改为 `docker-compose`。
