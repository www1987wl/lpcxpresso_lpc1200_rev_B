#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

if [[ -z ${ARM_GNU_BIN:-} && -x .tools/arm-gnu/bin/arm-none-eabi-gcc ]]; then
    ARM_GNU_BIN="$PWD/.tools/arm-gnu/bin"
fi
prefix="${ARM_GNU_BIN:+${ARM_GNU_BIN}/}arm-none-eabi-"
mkdir -p build

"${prefix}gcc" -mcpu=cortex-m0 -mthumb -std=c11 -Os -g3 -ffreestanding \
    -fno-builtin -ffunction-sections -fdata-sections -Wall -Wextra -Werror \
    -nostdlib -T firmware/lpc1227.ld -Wl,--gc-sections,-Map,build/adc-smoke.map \
    firmware/main.c -o build/adc-smoke.elf
"${prefix}objcopy" -O binary --gap-fill 0xff build/adc-smoke.elf build/adc-smoke.bin
"${prefix}size" build/adc-smoke.elf
python3 - <<'PY'
from pathlib import Path
from struct import unpack_from

image = Path("build/adc-smoke.bin").read_bytes()
vectors = unpack_from("<16I", image)
stack = vectors[0]
handlers = (vectors[index] for index in (1, 2, 3, 11, 14, 15))
if not (
    0x300 <= len(image) <= 0x20000
    and stack == 0x10002000
    and all(handler & 1 and 64 <= (handler & ~1) < 0x2fc for handler in handlers)
    and (sum(vectors[:8]) & 0xffffffff) == 0
    and image[0x2fc:0x300] == b"\xff" * 4
):
    raise SystemExit("Invalid LPC1227 flash image")
print(f"Image checks passed for {len(image)} bytes: vectors, checksum and CRP.")
PY
