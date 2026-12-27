#!/usr/bin/env bash
set -euo pipefail

KERNEL_DIR="${KERNEL_DIR:-$(pwd)/kernel}"
CLANG_DIR="${CLANG_DIR:-$(pwd)/clang}"
OUT_DIR="${OUT_DIR:-$(pwd)/out}"
DEFCONFIG="${DEFCONFIG:-everpal_defconfig}"
LTO_MODE="${LTO_MODE:-none}"
LOCALVERSION="${LOCALVERSION:--perf}"
JOBS="${JOBS:-$(nproc)}"

export PATH="${CLANG_DIR}/bin:${PATH}"
export ARCH=arm64
export SUBARCH=arm64

MAKE_ARGS=(
  -C "${KERNEL_DIR}"
  O="${OUT_DIR}"
  ARCH=arm64
  CC=clang
  LD=ld.lld
  AR=llvm-ar
  NM=llvm-nm
  OBJCOPY=llvm-objcopy
  OBJDUMP=llvm-objdump
  READELF=llvm-readelf
  STRIP=llvm-strip
  CLANG_TRIPLE=aarch64-linux-gnu-
  CROSS_COMPILE=aarch64-linux-gnu-
  CROSS_COMPILE_ARM32=arm-linux-gnueabi-
  LOCALVERSION="${LOCALVERSION}"
)

mkdir -p "${OUT_DIR}"

echo "==> Generating ${DEFCONFIG}..."
make "${MAKE_ARGS[@]}" "${DEFCONFIG}"

echo "==> Adjusting kernel config options (LTO=${LTO_MODE})..."
"${KERNEL_DIR}/scripts/config" --file "${OUT_DIR}/.config" \
  --disable CONFIG_LOCALVERSION_AUTO \
  --disable CONFIG_TRIM_UNUSED_KSYMS \
  --enable CONFIG_UNICODE \
  --enable CONFIG_MTK_MET_MEM_ALLOC \
  --enable CONFIG_TOUCHSCREEN_XIAOMI_TOUCHFEATURE \
  --enable CONFIG_MTK_AEE_FEATURE \
  --enable CONFIG_MTK_AEE_AED \
  --enable CONFIG_MTK_AEE_IPANIC \
  --enable CONFIG_MTK_AEE_HANG_DETECT

if [ "${LTO_MODE}" = "none" ]; then
  "${KERNEL_DIR}/scripts/config" --file "${OUT_DIR}/.config" \
    --disable CONFIG_LTO \
    --disable CONFIG_LTO_CLANG \
    --enable CONFIG_LTO_NONE \
    --disable CONFIG_CFI \
    --disable CONFIG_CFI_CLANG \
    --disable CONFIG_CFI_CLANG_SHADOW
else
  "${KERNEL_DIR}/scripts/config" --file "${OUT_DIR}/.config" \
    --enable CONFIG_LTO \
    --enable CONFIG_LTO_CLANG \
    --disable CONFIG_LTO_NONE
fi

make "${MAKE_ARGS[@]}" olddefconfig

echo "==> Building ARM64 kernel (${DEFCONFIG}) with ${JOBS} jobs..."
make -j"${JOBS}" "${MAKE_ARGS[@]}"

echo "==> Build artifacts in ${OUT_DIR}/arch/arm64/boot/:"
ls -lh "${OUT_DIR}/arch/arm64/boot/" || true
