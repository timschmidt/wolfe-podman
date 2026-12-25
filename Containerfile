FROM docker.io/library/rust:1.98-bookworm AS builder

ARG WOLFE_REPO_URL=https://github.com/timschmidt/wolfe.git
# A full commit id. The wrapper looks it up, so that new commits are not hidden by the layer cache.
ARG WOLFE_COMMIT

RUN apt-get update \
    && apt-get install -y --no-install-recommends clang cmake libprotobuf-dev protobuf-compiler \
    && rm -rf /var/lib/apt/lists/*

RUN git init -q /build \
    && cd /build \
    && git fetch -q --depth 1 "${WOLFE_REPO_URL}" "${WOLFE_COMMIT:?give a commit with --build-arg WOLFE_COMMIT=...}" \
    && git checkout -q FETCH_HEAD \
    && cargo build --release --locked --bin wolfe \
    && mv target/release/wolfe /usr/local/bin/wolfe \
    && rm -rf /build "${CARGO_HOME}/registry" "${CARGO_HOME}/git"

# Ubuntu's F3D is too old.
ADD --checksum=sha256:5ba00ea82c9b9c2510e73dd8bb45509cefcfe9482a3446110a2a7c2729ee60a0 \
    https://github.com/f3d-app/f3d/releases/download/v3.3.0/F3D-3.3.0-Linux-x86_64.tar.xz /tmp/f3d.tar.xz
RUN mkdir /opt/f3d && tar -C /opt/f3d --strip-components=1 -xf /tmp/f3d.tar.xz

FROM docker.io/library/ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
# 12 or 13. Wolfe itself works with either; this selects the libraries in the image.
ARG CUDA_MAJOR=12

# From CUDA, Wolfe only needs cuBLAS and NVRTC. libvulkan1 and the X and GL libraries let the
# driver's Vulkan implementation load, which speech recognition uses.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && curl -fsSL -o /usr/share/keyrings/cuda.gpg \
        https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2404/x86_64/cuda-archive-keyring.gpg \
    && echo 'deb [signed-by=/usr/share/keyrings/cuda.gpg] https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2404/x86_64/ /' \
        > /etc/apt/sources.list.d/cuda.list \
    && apt-get update \
    && case "${CUDA_MAJOR}" in \
        12) cuda=12-9 ;; \
        13) cuda=13-0 ;; \
        *) echo "CUDA_MAJOR must be 12 or 13, not ${CUDA_MAJOR}" >&2; exit 1 ;; \
    esac \
    && apt-get install -y --no-install-recommends \
        "cuda-nvrtc-${cuda}" \
        "cuda-toolkit-${cuda}-config-common" \
        "libcublas-${cuda}" \
        7zip \
        djvulibre-bin \
        ffmpeg \
        fonts-dejavu-core \
        fonts-liberation \
        ghostscript \
        libegl1 \
        libgl1 \
        libheif-examples \
        libheif-plugin-libde265 \
        libreoffice-calc \
        libreoffice-draw \
        libreoffice-impress \
        libreoffice-math \
        libreoffice-writer \
        libvulkan1 \
        libx11-6 \
        libxcursor1 \
        libxext6 \
        tini \
        unrar \
    && rm -rf /var/lib/apt/lists/* \
    && ldconfig \
    && ldconfig -p | grep -q "libcublas.so.${CUDA_MAJOR}" \
    && ldconfig -p | grep -q "libnvrtc.so.${CUDA_MAJOR}" \
    && for program in 7z ddjvu djvutxt ffmpeg ffprobe heif-convert ps2pdf soffice tar unrar; do \
        command -v "${program}" || { echo "${program} is missing" >&2; exit 1; }; \
    done

# The wrapper maps this user to the one who runs it, so files keep their owner.
RUN useradd --uid 1001 --create-home --shell /usr/sbin/nologin wolfe \
    && install -d -o wolfe -g wolfe /data /models

COPY --from=builder /opt/f3d /opt/f3d
RUN ln -s /opt/f3d/bin/f3d /usr/local/bin/f3d \
    && ! ldd /opt/f3d/bin/f3d | grep 'not found' \
    && f3d --version

COPY --from=builder /usr/local/bin/wolfe /usr/local/bin/wolfe

# Kernels tuned for the GPU are cached under XDG_CACHE_HOME; finding them again takes minutes.
ENV HF_HOME=/models XDG_CACHE_HOME=/models/cache WOLFE_DB=/data/wolfe.lance
USER wolfe
WORKDIR /home/wolfe
VOLUME ["/data", "/models"]
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/wolfe"]
CMD ["--help"]
