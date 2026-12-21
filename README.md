# POCO M4 Pro 5G (`evergreen`) — Сборка стокового ядра `4.14.186`

## Информация об устройстве
- **Модель:** POCO M4 Pro 5G (`21091116AG`, кодовое имя `evergreen`)
- **Процессор:** MediaTek Dimensity 810 (`mt6833`)
- **ОС:** Android 13 / MIUI 14 (`V14.0.2.0.TGBMIXM`, `TP1A.220624.014`)
- **Стоковое ядро:** `4.14.186-perf-g46e858b6644e` (AOSP Clang 11.0.1 `r383902`, `LLD 11.0.1`)
- **Загрузчик / vbmeta:** разблокированы (`unlocked`), активный слот `_a`
- **Формат `boot_a`:** Android Boot Image Header v2 (`pagesize=2048`, `base=0x40078000`, `Image.gz-dtb` + `mediatek/evergreen.dtb`)
- **Конфиг с телефона:** сохранён в `device_info/config.gz` и распакован в `device_info/phone.config`

> В отличие от GKI-ядер (например 5.15), `mt6833` использует non-GKI ветку `4.14`. Для совместимости с **MIUI 14 / Android 13** базовые исходники берутся из [`xiaomi-mt6833-dev/kernel_xiaomi_mt6833`](https://github.com/xiaomi-mt6833-dev/kernel_xiaomi_mt6833) (ветка `lineage-21`, `everpal_defconfig`), где совпадают ключевые подсистемы телефона (`CONFIG_MICROTRUST_TEE_VERSION="400"`, `CONFIG_MTK_GPU_VERSION="mali valhall r32p1"`, `CONFIG_UNICODE=y`).

---

## Способ 1: Сборка в облаке через GitHub Actions (рекомендуется)
1. Создайте репозиторий на GitHub (например `evergreen_kernel`) и загрузите туда эту папку:
   ```bash
   git add .
   git commit -m "Initial evergreen 4.14.186 kernel build setup"
   git remote add origin https://github.com/<ВАШ_НИК>/evergreen_kernel.git
   git push -u origin main
   ```
2. Откройте вкладку **Actions** → **Build POCO M4 Pro 5G (evergreen) Stock Kernel 4.14.186**.
3. Нажмите **Run workflow** (значения по умолчанию: `evergreen_defconfig`, `lto_mode=full`, `localversion=-perf`).
   - Если сборка с `full` LTO будет слишком долгой или упрётся в память, можно выбрать `lto_mode=none` (быстрее, но отключает LTO и CFI).
4. После завершения скачайте архив `evergreen-stock-4.14.186-...` из раздела **Artifacts**.

В архиве `dist/` будут:
- `Image.gz-dtb` — сжатое ядро с приклеенным DTB (`mediatek/evergreen.dtb`)
- `Image.gz` / `Image` — если сгенерированы
- `evergreen.dtb` — отдельный DTB
- `kernel.config`, `System.map`, `Module.symvers`, `SHA256SUMS.txt`

---

## Способ 2: Локальная сборка (Linux / WSL2)
Требуется **~15–20 ГБ** свободного места на Linux-файловой системе (например `~/evergreen_kernel`).

```bash
chmod +x build.sh build_local.sh
./build_local.sh --install-deps
# для повторных сборок:
./build_local.sh
```

---

## Упаковка в `boot_new.img` (Windows / Linux)
1. Снимите бэкап стокового `boot_a` (требуется root или TWRP/OrangeFox):
   ```bash
   adb shell "su -c 'dd if=/dev/block/by-name/boot_a of=/data/local/tmp/boot_a_stock.img bs=1M && chmod 644 /data/local/tmp/boot_a_stock.img'"
   adb pull /data/local/tmp/boot_a_stock.img device_info/boot_a_stock.img
   adb shell "rm -f /data/local/tmp/boot_a_stock.img"
   ```
2. Упакуйте новый `Image.gz-dtb` (если стоковый `boot_a` содержит отдельный `dtb`, можно также передать `--dtb dist/evergreen.dtb`):
   ```bash
   python3 repack_boot.py \
     --stock-boot device_info/boot_a_stock.img \
     --kernel dist/Image.gz-dtb \
     --output dist/boot_new.img
   ```
3. *(Опционально)* Прошивка вручную в `fastboot` (при неудаче откатитесь прошивкой `boot_a_stock.img`):
   ```bash
   fastboot flash boot_a dist/boot_new.img
   fastboot reboot
   ```

*(ВЫ ДЕЛАЕТЕ ВСЁ НА СВОЙ СТРАХ И РИСК. Всегда держите под рукой стоковый `boot_a_stock.img`.)*
