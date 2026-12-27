#!/usr/bin/env bash
set -euo pipefail

# Local build helper for Linux / WSL2 (requires ~15-20 GB free on a Linux filesystem, e.g. ~/evergreen_kernel)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_REPO="${KERNEL_REPO:-https://github.com/xiaomi-mt6833-dev/kernel_xiaomi_mt6833.git}"
KERNEL_REF="${KERNEL_REF:-lineage-21}"
KERNEL_DIR="${KERNEL_DIR:-${SCRIPT_DIR}/kernel}"
CLANG_DIR="${CLANG_DIR:-${SCRIPT_DIR}/clang}"
OUT_DIR="${OUT_DIR:-${SCRIPT_DIR}/out}"
DIST_DIR="${DIST_DIR:-${SCRIPT_DIR}/dist}"
CLANG_URL="https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/master-kernel-build-2021/clang-r383902.tar.gz"

if [ "${1:-}" = "--install-deps" ]; then
  echo "==> Installing system dependencies..."
  sudo apt-get update
  sudo apt-get install -y --no-install-recommends \
    bc bison build-essential cpio curl device-tree-compiler flex git \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabi binutils-aarch64-linux-gnu binutils-arm-linux-gnueabi \
    libelf-dev libssl-dev lz4 python3 rsync tar xz-utils zlib1g-dev zstd
fi

if [ ! -x "${CLANG_DIR}/bin/clang" ]; then
  echo "==> Downloading AOSP Clang 11.0.1 (r383902)..."
  mkdir -p "${CLANG_DIR}"
  curl -fsSL "${CLANG_URL}" -o /tmp/clang-r383902.tar.gz
  tar -xzf /tmp/clang-r383902.tar.gz -C "${CLANG_DIR}"
  rm -f /tmp/clang-r383902.tar.gz
fi

if [ ! -d "${KERNEL_DIR}/.git" ]; then
  echo "==> Cloning kernel source (${KERNEL_REPO} @ ${KERNEL_REF})..."
  git clone --depth=1 --branch "${KERNEL_REF}" "${KERNEL_REPO}" "${KERNEL_DIR}"
fi

if compgen -G "${SCRIPT_DIR}/patches/*.patch" > /dev/null; then
  for p in "${SCRIPT_DIR}"/patches/*.patch; do
    echo "==> Applying ${p}..."
    git -C "${KERNEL_DIR}" apply --check "${p}" && git -C "${KERNEL_DIR}" apply "${p}"
  done
fi

KERNEL_DIR="${KERNEL_DIR}" \
CLANG_DIR="${CLANG_DIR}" \
OUT_DIR="${OUT_DIR}" \
DEFCONFIG="${DEFCONFIG:-everpal_defconfig}" \
LTO_MODE="${LTO_MODE:-none}" \
LOCALVERSION="${LOCALVERSION:--perf}" \
JOBS="${JOBS:-$(nproc)}" \
  "${SCRIPT_DIR}/build.sh"

mkdir -p "${DIST_DIR}"
for f in Image.gz-dtb Image.gz Image; do
  [ -f "${OUT_DIR}/arch/arm64/boot/${f}" ] && cp "${OUT_DIR}/arch/arm64/boot/${f}" "${DIST_DIR}/${f}"
done
[ -f "${OUT_DIR}/arch/arm64/boot/dts/mediatek/evergreen.dtb" ] && cp "${OUT_DIR}/arch/arm64/boot/dts/mediatek/evergreen.dtb" "${DIST_DIR}/evergreen.dtb"
cp "${OUT_DIR}/.config" "${DIST_DIR}/kernel.config"
[ -f "${OUT_DIR}/System.map" ] && cp "${OUT_DIR}/System.map" "${DIST_DIR}/System.map"
(cd "${DIST_DIR}" && sha256sum Image* evergreen.dtb 2>/dev/null > SHA256SUMS.txt || true)
echo "==> Done. Artifacts saved to ${DIST_DIR}/"
