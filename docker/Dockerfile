# SYSTRIX DevStack - 统一开发镜像（CPU/GPU 通过 BASE_IMAGE 区分）
# 构建示例:
#   CPU（默认）: docker build -f docker/Dockerfile .
#   GPU:         docker build -f docker/Dockerfile --build-arg BASE_IMAGE=nvidia/cuda:12.1.0-base-ubuntu22.04 .

ARG BASE_IMAGE=ubuntu:22.04
FROM ${BASE_IMAGE}

ENV DEBIAN_FRONTEND=noninteractive

# 可选：构建时传 --build-arg UBUNTU_MIRROR=http://mirrors.aliyun.com 避免 archive.ubuntu.com 502
ARG UBUNTU_MIRROR
RUN if [ -n "$UBUNTU_MIRROR" ]; then \
    sed -i "s|http://archive.ubuntu.com|$UBUNTU_MIRROR|g; s|http://security.ubuntu.com|$UBUNTU_MIRROR|g" /etc/apt/sources.list; \
    fi \
    && echo 'Acquire::Retries "3"; Acquire::http::Timeout "120";' > /etc/apt/apt.conf.d/80-retries

# 启用 universe 源（nodejs/npm 等在此），再安装依赖
RUN apt-get update \
    && apt-get install -y --no-install-recommends software-properties-common \
    && add-apt-repository -y universe \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
    build-essential \
    gcc g++ \
    clang \
    cmake \
    ninja-build \
    git \
    curl \
    wget \
    zip \
    unzip \
    tar \
    pkg-config \
    ca-certificates \
    gnupg \
    lsb-release \
    bison \
    flex \
    autoconf \
    python3 \
    python3-pip \
    python3-venv \
    nodejs \
    npm \
    redis-tools \
    postgresql-client \
    libjsoncpp-dev \
    uuid-dev \
    zlib1g-dev \
    openssl \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Install PNPM
RUN npm install -g pnpm

# ===============================
# 安装 Miniconda
# ===============================

RUN wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh \
    -O /tmp/miniconda.sh && \
    bash /tmp/miniconda.sh -b -p /opt/conda && \
    rm /tmp/miniconda.sh

ENV PATH="/opt/conda/bin:$PATH"

# 通过 conda config 写入 root 用户的 channels（官方 defaults 源），并接受官方源 ToS
RUN /opt/conda/bin/conda config --add channels defaults && \
    /opt/conda/bin/conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/main && \
    /opt/conda/bin/conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/r

# ===============================
# 创建 AI 环境（依赖集中管理）
# ===============================

RUN /opt/conda/bin/conda create -n ai python=3.10 -y

COPY requirements-ai.txt /tmp/requirements-ai.txt
RUN /opt/conda/bin/conda run -n ai pip install --upgrade pip && \
    /opt/conda/bin/conda run -n ai pip install -r /tmp/requirements-ai.txt && \
    rm /tmp/requirements-ai.txt

# Install vcpkg & drogon
RUN git clone https://github.com/microsoft/vcpkg /opt/vcpkg \
    && /opt/vcpkg/bootstrap-vcpkg.sh

ENV VCPKG_ROOT=/opt/vcpkg

RUN /opt/vcpkg/vcpkg install drogon[core,ctl,orm,postgres,sqlite3]:x64-linux

ENV PATH=$VCPKG_ROOT:$VCPKG_ROOT/installed/x64-linux/tools/drogon:$PATH

# ===============================
# 工作目录
# ===============================

WORKDIR /workspace

# 默认进入 conda 环境
RUN echo "conda activate ai" >> ~/.bashrc
