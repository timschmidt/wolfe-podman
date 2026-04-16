#!/usr/bin/env bash
set -euo pipefail

cpu_count="$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc 2>/dev/null || printf '1')"

export HOME="${HOME:-/home/wolfe}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-/cache/xdg}"
export HF_HOME="${HF_HOME:-/cache/huggingface}"
export HF_HUB_CACHE="${HF_HUB_CACHE:-${HF_HOME}/hub}"
export TRANSFORMERS_CACHE="${TRANSFORMERS_CACHE:-${HF_HOME}/transformers}"
export TORCH_HOME="${TORCH_HOME:-/cache/torch}"
export TFHUB_CACHE_DIR="${TFHUB_CACHE_DIR:-/cache/tfhub}"
export PIP_CACHE_DIR="${PIP_CACHE_DIR:-/cache/pip}"
export HF_HUB_ENABLE_HF_TRANSFER="${HF_HUB_ENABLE_HF_TRANSFER:-1}"
export VIRTUAL_ENV="${VIRTUAL_ENV:-/opt/wolfe/.venv}"
export PATH="${VIRTUAL_ENV}/bin:${PATH}"

export OMP_NUM_THREADS="${OMP_NUM_THREADS:-${cpu_count}}"
export OPENBLAS_NUM_THREADS="${OPENBLAS_NUM_THREADS:-${cpu_count}}"
export MKL_NUM_THREADS="${MKL_NUM_THREADS:-${cpu_count}}"
export NUMEXPR_NUM_THREADS="${NUMEXPR_NUM_THREADS:-${cpu_count}}"
export RAYON_NUM_THREADS="${RAYON_NUM_THREADS:-${cpu_count}}"
export TF_NUM_INTRAOP_THREADS="${TF_NUM_INTRAOP_THREADS:-${cpu_count}}"
export TF_NUM_INTEROP_THREADS="${TF_NUM_INTEROP_THREADS:-${cpu_count}}"

mkdir -p \
  "${HOME}" \
  "${XDG_CACHE_HOME}" \
  "${HF_HOME}" \
  "${HF_HUB_CACHE}" \
  "${TRANSFORMERS_CACHE}" \
  "${TORCH_HOME}" \
  "${TFHUB_CACHE_DIR}" \
  "${PIP_CACHE_DIR}"

cd /opt/wolfe

if [[ $# -eq 0 ]]; then
  set -- --help
fi

exec /usr/local/bin/wolfe "$@"
