# SYSTRIX DevStack：一套面向 AI + C++ 的现代开发环境

这篇文档记录的是我为自己搭建的开发环境 **SYSTRIX DevStack**，你也可以直接拿来作为模板或参考。

它主要解决这几个痛点：

- 想同时玩 **C++ 后端（Drogon）**、**Python AI（Flask + Ultralytics/YOLO）**，环境一团乱；
- Windows + WSL + Docker + GPU，经常一不小心就“炸环境”；
- 每次新建项目都要重新折腾数据库、向量库、对象存储，非常浪费时间。

所以我做了一套开箱即用的 DevStack，特点是：

- 基于 **Docker + VS Code Dev Containers**，一键进容器开发；
- 支持 **CPU / GPU 双模式**，自动检测有没有 NVIDIA GPU；
- 带好 **PostgreSQL**，可按需启用 **Redis / Qdrant / MinIO / MySQL**；
- 内置若干模板：Flask API、YOLO 推理、Drogon C++ 服务、C++ 小程序等。

---

## 一、整体结构一眼看懂

项目根目录大致结构：

```text
.devcontainer/           # VS Code Dev Containers 配置
  docker-compose.yml     # 主编排（默认 CPU）
  docker-compose.gpu.yml # GPU 覆盖（与脚本启动共用）
  devcontainer.json

docker/
  Dockerfile             # 统一开发镜像（CPU/GPU 通过 BASE_IMAGE 区分）
  start.sh               # 从 docker/ 或仓库根启动整个 DevStack

scripts/
  start-dev.sh           # 推荐脚本入口，自动检测 CPU / GPU
  detect-gpu.sh          # 检测是否存在 NVIDIA GPU（nvidia-smi）

templates/
  flask/                 # Flask + SocketIO 示例
  vision/                # Ultralytics YOLO 示例
  drogon/                # Drogon C++ 示例（CMake）
  cpp/                   # 简单 C++ main 模板（输出 helloword）

requirements-ai.txt      # AI / Python 运行时依赖清单
README.md                # 开发环境说明
SYSTRIXDevStack.md       # 本文，即 DevStack 设计说明
.gitignore               # Git 忽略规则
```

核心理念是：**开发体验尽量统一**——无论是用 VS Code Dev Containers 还是纯脚本，你看到的环境都是同一套。

---

## 二、开发容器里都有什么？

在 `docker/Dockerfile` 里，主要做了几件事：

- **基础镜像**：
  - CPU 模式：`ubuntu:24.04`（默认）
  - GPU 模式：`nvidia/cuda:12.1.0-base-ubuntu22.04`（通过 `BASE_IMAGE` 参数切换）
- **系统工具链**：
  - C/C++：`gcc g++ clang cmake ninja-build`
  - 常规工具：`git curl wget zip unzip tar pkg-config`
  - 安全与系统库：`ca-certificates gnupg lsb-release openssl libssl-dev`
- **Python 运行时**：
  - 安装 Miniconda，创建 `ai` 环境（Python 3.10）
  - 所有 AI 相关 Python 包都集中在 `requirements-ai.txt`，如：

    ```text
    numpy
    opencv-python
    onnxruntime
    ultralytics
    flask
    flask-socketio
    ```

  - 构建时统一用：

    ```dockerfile
    RUN /opt/conda/bin/conda create -n ai python=3.10 -y
    COPY requirements-ai.txt /tmp/requirements-ai.txt
    RUN /opt/conda/bin/conda run -n ai pip install --upgrade pip && \
        /opt/conda/bin/conda run -n ai pip install -r /tmp/requirements-ai.txt && \
        rm /tmp/requirements-ai.txt
    ```

- **Node / PNPM**：
  - 安装 `nodejs npm` 和全局 `pnpm`
- **数据库/网络相关开发包（给 C++ 用）**：
  - `postgresql-client`、`libjsoncpp-dev`、`uuid-dev`、`zlib1g-dev` 等
- **Drogon**：
  - 当前示例使用 vcpkg 安装 drogon（后续可以切到 `apt install libdrogon-dev` 以减小体积）

这样一来，Python 侧依赖完全集中在 `requirements-ai.txt`，本地如果想复用同一套，也可以直接：

```bash
pip install -r requirements-ai.txt
```

---

## 三、VS Code Dev Containers 用法

我更推荐用 VS Code 的 Dev Containers 来直接“进容器写代码”。

### 1. devcontainer.json

`.devcontainer/devcontainer.json`：

```json
{
  "name": "SYSTRIX DevStack",
  "dockerComposeFile": "docker-compose.yml",
  "service": "dev",
  "workspaceFolder": "/workspace",
  "shutdownAction": "stopCompose",
  "customizations": {
    "vscode": {
      "extensions": [
        "ms-vscode.cpptools",
        "ms-python.python",
        "ms-azuretools.vscode-docker",
        "esbenp.prettier-vscode",
        "ms-vscode.cmake-tools"
      ]
    }
  }
}
```

含义：

- 使用 `.devcontainer/docker-compose.yml`
- 主开发服务是 `dev`
- 容器内工作目录 `/workspace`（映射到宿主机仓库根）

### 2. docker-compose.yml（CPU 模式）

主要部分：

```yaml
services:
  dev:
    image: systrix-devstack-dev:${DEVSTACK_VARIANT:-cpu}
    build:
      context: ..
      dockerfile: docker/Dockerfile
      args:
        BASE_IMAGE: ${BASE_IMAGE:-ubuntu:24.04}
        UBUNTU_MIRROR: ${UBUNTU_MIRROR:-http://mirrors.aliyun.com}
    volumes:
      - ..:/workspace
    ports:
      - "5000:5000"
      - "8000:8000"
    tty: true
    depends_on:
      - postgres

  postgres:
    image: postgres:16
    environment:
      POSTGRES_PASSWORD: 123456
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data

volumes:
  postgres_data:
```

特点：

- `dev` 使用统一 Dockerfile 构建镜像
- 将本地源码挂进容器 `/workspace`，改代码无需重建镜像
- 暴露常用端口：`5000`（Flask）、`8000`（Drogon）、`5432`（Postgres）
- Postgres 使用 named volume 持久化数据

### 3. docker-compose.gpu.yml（GPU 覆盖）

GPU 环境只需要“叠一层配置”：

```yaml
services:
  dev:
    image: systrix-devstack-dev:gpu
    build:
      context: ..
      dockerfile: docker/Dockerfile
      args:
        BASE_IMAGE: nvidia/cuda:12.1.0-base-ubuntu22.04
        UBUNTU_MIRROR: ${UBUNTU_MIRROR:-http://mirrors.aliyun.com}
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
```

当同时使用 `docker-compose.yml + docker-compose.gpu.yml` 时：

- `BASE_IMAGE` 被覆盖为 CUDA 镜像
- `dev` 服务的镜像 tag 变为 `systrix-devstack-dev:gpu`

Dev Containers 默认只读取主 compose（CPU 版），GPU 通过脚本来启用（见下一节）。

---

## 四、脚本启动：自动选择 CPU / GPU

除了 VS Code，我也想在终端里“一键拉起整套 DevStack”，而且能自动判断有没有 GPU。

### 1. detect-gpu.sh

```bash
#!/bin/bash

if command -v nvidia-smi &> /dev/null
then
    echo "gpu"
else
    echo "cpu"
fi
```

### 2. scripts/start-dev.sh

```bash
#!/bin/bash
# 从仓库根目录执行: ./scripts/start-dev.sh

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
```

逻辑：

- 自动检测 `nvidia-smi` 是否存在
- 有 GPU → 叠加 GPU compose，构建并启动 GPU 镜像
- 无 GPU → 只用 CPU compose，构建并启动 CPU 镜像

脚本和 Dev Containers 共享同一套 Dockerfile / compose，避免“两套环境不同步”的问题。

---

## 五、模板：开箱即可玩的几个示例

为了验证环境是否正常，我准备了几个最小可运行的模板。

### 1. Flask + SocketIO（Python Web API）

`templates/flask/app.py`：

```python
from flask import Flask
from flask_socketio import SocketIO

app = Flask(__name__)
socketio = SocketIO(app)

@app.route("/")
def index():
    return "SYSTRIX Flask API"

if __name__ == "__main__":
    socketio.run(app, host="0.0.0.0", port=5000)
```

在 dev 容器中：

```bash
conda activate ai
python templates/flask/app.py
# 浏览器访问 http://localhost:5000
```

### 2. YOLO 推理（Ultralytics）

`templates/vision/yolo_test.py`：

```python
from ultralytics import YOLO

model = YOLO("yolov8n.pt")
results = model("https://ultralytics.com/images/bus.jpg")
print(results)
```

在 dev 容器中：

```bash
conda run -n ai python templates/vision/yolo_test.py
```

如果显卡和 CUDA 配置正确，这段会自动使用 GPU，否则退回 CPU。

### 3. Drogon C++ 简易服务

`templates/drogon/main.cc`：

```cpp
#include <drogon/drogon.h>

int main()
{
    drogon::app()
        .addListener("0.0.0.0", 8000)
        .run();
}
```

`templates/drogon/CMakeLists.txt`：

```cmake
cmake_minimum_required(VERSION 3.16)

project(systrix_drogon)

find_package(Drogon CONFIG REQUIRED)

add_executable(app main.cc)

target_link_libraries(app Drogon::Drogon)
```

在 dev 容器中：

```bash
mkdir -p build && cd build
cmake ../templates/drogon
cmake --build .
./app          # 监听 8000
```

浏览器访问 `http://localhost:8000`（compose 中映射了 `"8000:8000"`）。

### 4. 简单 C++ 模板

`templates/cpp/main.cpp`：

```cpp
#include <iostream>

int main() {
    std::cout << "helloword" << std::endl;
    return 0;
}
```

用于快速验证 C++ 工具链，或者作为你自己 C++ 项目的起点。

---

## 六、小结

SYSTRIX DevStack 的目标是：**用一个统一的容器开发环境，把“环境折腾”这件事尽量一次性解决**。

- VS Code 用户可以直接用 Dev Containers：**Reopen in Container 即可**；
- 习惯命令行的可以用脚本启动：`./scripts/start-dev.sh`，自动检测 CPU / GPU；
- C++ / Python / AI / 数据库 / 模板 都打包在同一个 DevStack 里，开箱即用。

如果你也在折腾类似组合（Drogon + Flask + YOLO + Postgres ...），可以参考这套结构来搭你自己的 DevStack：  
**关键在于：统一入口（Dockerfile + compose）、细分职责（开发 vs 运行）、以及少量可运行的模板示例。**

目前 DevStack 已经基本可用，但还有一些可以进一步打磨的地方。非常期待您的参和完善。

