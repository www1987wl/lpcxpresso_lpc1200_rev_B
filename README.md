# LPCXpresso LPC1200 Rev B ADC smoke test

The LPC1227/301 starts an AD0 conversion every 10 ms and toggles onboard
LED2 after every 25 consecutive completed conversions. The LED output is
cleared on a timeout. The test uses board power and the onboard LPC-Link.
Any ADC result, including zero, counts if the ADC signals completion.

## Build

Use Bash, Python 3 and the Arm GNU Toolchain for the `arm-none-eabi`
target. This project was verified with Arm GNU Toolchain 14.3.Rel1
(GCC 14.3.1, GDB 15.2.90). Download that version from
[Arm](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads),
verify the published checksum and unpack it from the repository root.

```sh
mkdir -p .tools
tar -xJf /path/to/arm-gnu-toolchain-14.3.rel1-x86_64-arm-none-eabi.tar.xz -C .tools
ln -s arm-gnu-toolchain-14.3.rel1-x86_64-arm-none-eabi .tools/arm-gnu
./build.sh
```

An existing toolchain can be selected with
`ARM_GNU_BIN=/path/to/toolchain/bin ./build.sh`. The script generates
`build/adc-smoke.elf` with debug symbols and `build/adc-smoke.bin` for
flash readback comparison. It validates the stack pointer, Thumb handler
addresses, ROM boot checksum and code-read-protection word.

## Prepare the onboard LPC-Link

Download and unpack the Linux installer for [NXP LPCXpresso IDE 8.2.2
build 650](https://www.nxp.com/webapp/swlicensing/sso/downloadSoftware.sp?catid=LPCXPRESSO).
The Redlink tools are 32-bit. On Ubuntu 26.04.1 x86-64, use the
following commands to extract Ubuntu packages into the project. The
`lpcxpresso.sh` wrapper runs the installer and debugger in a Bubblewrap
namespace with the project-local loader and libraries. It needs
`bwrap` and enabled user namespaces. The listed i386 packages require
an APT index that includes i386.

```sh
mkdir -p .tools/lpcxpresso/{debs,runtime}
(
  cd .tools/lpcxpresso/debs
  apt-get download libc6-i386 lib32gcc-s1 lib32stdc++6 \
    libusb-0.1-4:i386 libusb-1.0-0:i386 libudev1:i386 \
    zlib1g:i386 libncurses6:i386 libtinfo6:i386
  for pkg in ./*.deb; do dpkg-deb -x "$pkg" ../runtime; done
)
./lpcxpresso.sh --install /path/to/Installer_LPCXpresso_8.2.2_650_Linux-x86
./lpcxpresso.sh ./crt_emu_cm_redlink -v
```

The host account needs USB access in DFU mode (`0471:df55`) and once
booted (`1fc9:0009`). On this host an administrator granted the active
desktop session access to the matching LPC-Link devices using udev's
`uaccess` tag. When the board enumerates as `0471:df55`, boot the probe
with `dfu-util` 0.11. This loads NXP's probe image into RAM. It is needed
again after a USB power cycle.
[NXP LPC-Link boot instructions](https://community.nxp.com/t5/LPCXpresso-IDE-FAQs/Booting-LPC-Link/m-p/468006).

```sh
dfu-util -d 0471:df55 -c 0 -t 2048 -R \
  -D .tools/lpcxpresso/vendor/lpcxpresso/bin/LPCXpressoWIN.enc
lsusb -d 1fc9:0009
```

## Flash and verify

The unregistered NXP tool permits this image in GDB debug mode. The verified
flow uses the 128 KiB flash driver selected for LPC1227/301. Run these Bash
commands from the repository root.

```sh
gdb="${ARM_GNU_BIN:-$PWD/.tools/arm-gnu/bin}/arm-none-eabi-gdb"
probe="target extended-remote | \"$PWD/lpcxpresso.sh\" ./crt_emu_cm_redlink -p LPC1227/301 --wire=winusb"

# Save the current flash before programming.
backup=$(mktemp -d "$PWD/build/pre-flash.XXXXXX")
"$gdb" --batch -nx build/adc-smoke.elf -ex "$probe" \
  -ex "dump binary memory $backup/flash.bin 0x0 0x20000" \
  -ex 'monitor ondisconnect cont'
test "$(stat -c %s "$backup/flash.bin")" -eq 131072

# Disable the boot ROM watchdog before running the flash driver.
"$gdb" --batch -nx build/adc-smoke.elf \
  -ex "$probe --connectscript=Scripts/LPC12XXConnect.scp" \
  -ex 'set mem inaccessible-by-default off' \
  -ex 'set {unsigned int}0x40004000 = 0' \
  -ex 'set {unsigned int}0x40004008 = 0xaa' \
  -ex 'set {unsigned int}0x40004008 = 0x55' \
  -ex 'monitor flash_load_option no_mass_at_0' -ex load

# Reconnect after programming to read the target flash.
"$gdb" --batch -nx build/adc-smoke.elf -ex "$probe" \
  -ex "dump binary memory $PWD/build/readback.bin 0x0 0x300" \
  -ex 'monitor ondisconnect cont'
cmp build/adc-smoke.bin build/readback.bin
```

LED2 toggles about every 250 ms. To verify with GDB, read the first three
32-bit words of `adc_status`, run the CPU for at least a second, interrupt
it and read again. The first word is `0x41444330`, the second counts
completed conversions, and the third counts timeouts. Finish the session
with `monitor ondisconnect cont` to leave the firmware running.

## Verification on 2026-11-27

- Clean rebuild on Ubuntu 26.04.1 x86-64 with Python 3.14.4 passed the
  image checks.
- LPC-Link Probe v1.3 booted as `1fc9:0009`. The target's device ID
  `0x3670002b` matched LPC1227/301.
- Backed up the previous 128 KiB flash locally. Programmed the smoke-test
  firmware, reconnected and compared all 768 bytes. Build and readback
  both had SHA-256
  `9f507143de932bc9aa3b6ba93770c95e8d3bbb4348aedd95908fc454da3b6b76`.
- In 1.2 seconds, the conversion count increased from 1,083 to 1,202
  with zero timeouts. Consecutive stops at the LED toggle showed PIO0_7
  high, then low, with 25 completed conversions between the two stops.

[NXP UM10441](https://www.nxp.com/docs/en/user-guide/UM10441.pdf)
documents the flash, watchdog and ADC.
The [Rev B schematic](https://www.embeddedartists.com/wp-content/uploads/2018/07/LPCXpressoLPC1200revB.pdf)
identifies LED2 on PIO0_7 and AD0 on PIO0_30.
