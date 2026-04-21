# syntax=docker/dockerfile:1.7

ARG WOLFE_REPO_URL=https://github.com/timschmidt/wolfe.git
ARG WOLFE_REPO_REF=main

FROM docker.io/library/rust:1.91-bookworm AS builder

ARG WOLFE_REPO_URL
ARG WOLFE_REPO_REF

WORKDIR /build

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        clang \
        cmake \
        git \
        libprotobuf-dev \
        libssl-dev \
        protobuf-compiler \
        pkg-config \
        python3 \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch "${WOLFE_REPO_REF}" "${WOLFE_REPO_URL}" /build/wolfe

WORKDIR /build/wolfe

RUN cargo build --release \
    && strip target/release/wolfe

FROM docker.io/nvidia/cuda:12.8.1-cudnn-runtime-ubuntu24.04

ARG DEBIAN_FRONTEND=noninteractive

ENV HOME=/home/wolfe
ENV XDG_CACHE_HOME=/cache/xdg
ENV HF_HOME=/cache/huggingface
ENV HF_HUB_CACHE=/cache/huggingface/hub
ENV TRANSFORMERS_CACHE=/cache/huggingface/transformers
ENV TORCH_HOME=/cache/torch
ENV TFHUB_CACHE_DIR=/cache/tfhub
ENV PIP_CACHE_DIR=/cache/pip
ENV VIRTUAL_ENV=/opt/wolfe/.venv
ENV PATH=/opt/wolfe/.venv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ENV PYTHONUNBUFFERED=1
ENV HF_HUB_ENABLE_HF_TRANSFER=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        f3d \
        ffmpeg \
        libreoffice \
        libegl1 \
        libgl1 \
        libglib2.0-0 \
        libgomp1 \
        libopengl0 \
        libosmesa6 \
        libsndfile1 \
        mupdf-tools \
        p7zip-full \
        python3 \
        python3-pip \
        python3-venv \
        tini \
        unrar-free \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --create-home --shell /bin/bash wolfe

WORKDIR /opt/wolfe

COPY requirements-wolfe.txt /tmp/requirements-wolfe.txt

RUN mkdir -p /cache/huggingface /cache/torch /cache/tfhub /cache/xdg /cache/pip \
    && python3 -m venv "${VIRTUAL_ENV}" \
    && python -m pip install --no-cache-dir --upgrade pip setuptools wheel \
    && python -m pip install --no-cache-dir \
        --extra-index-url https://download.pytorch.org/whl/cu128 \
        -r /tmp/requirements-wolfe.txt \
    && rm -rf /root/.cache/pip /cache/pip/* /tmp/requirements-wolfe.txt \
    && chown -R wolfe:wolfe /cache /home/wolfe /opt/wolfe

COPY --from=builder /build/wolfe/target/release/wolfe /usr/local/bin/wolfe
COPY --from=builder --chown=wolfe:wolfe /build/wolfe/scripts /opt/wolfe/scripts
COPY entrypoint.sh /usr/local/bin/wolfe-entrypoint

RUN chmod 0755 /usr/local/bin/wolfe-entrypoint

USER wolfe

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/wolfe-entrypoint"]
CMD ["--help"]
