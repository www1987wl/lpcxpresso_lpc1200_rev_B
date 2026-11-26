# LPCXpresso LPC1200 Rev B ADC smoke test

The firmware targets the LPC1227/301 on the LPCXpresso LPC1200 Rev B.
It starts one AD0 conversion every 10 ms and toggles the onboard LED2 after
every 25 consecutive completed conversions. LED2 goes off on a conversion
timeout. The test requires only board power and a programming connection.
The value at the analog input is outside the acceptance criteria.

## Build

On Ubuntu, use Bash, Python 3 and the Arm GNU Toolchain for the
`arm-none-eabi` target. The verified compiler was Arm GNU Toolchain
14.3.Rel1 (GCC 14.3.1). On this workstation the project uses a symlink under
`.tools/` to a compatible existing toolchain.

For a fresh setup, download the Linux x86-64 bare-metal 14.3.Rel1 archive
from [Arm](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads)
and verify its published checksum, then run from the repository root.

```sh
mkdir -p .tools
tar -xJf /path/to/arm-gnu-toolchain-14.3.rel1-x86_64-arm-none-eabi.tar.xz -C .tools
ln -s arm-gnu-toolchain-14.3.rel1-x86_64-arm-none-eabi .tools/arm-gnu
./build.sh
```

An existing toolchain can also be selected with
`ARM_GNU_BIN=/path/to/toolchain/bin ./build.sh`. The script outputs
`build/adc-smoke.bin` for flashing and `build/adc-smoke.elf` with debug
symbols. It checks the initial stack pointer, Thumb handler addresses,
the ROM boot checksum and the code-read-protection word.

## Onboard LPC-Link and acceptance

1. Use the Linux release of LPCXpresso IDE 8.2.2 (build 650) from NXP. The
   onboard LPC-Link starts as USB `0471:df55`. The tool can load its probe
   firmware into RAM, after which it enumerates as `1fc9:0009` or
   `1fc9:0007`. The host account needs access to the device in both modes.
   [NXP download page](https://www.nxp.com/webapp/swlicensing/sso/downloadSoftware.sp?catid=LPCXPRESSO),
   [NXP LPC-Link boot instructions](https://community.nxp.com/t5/LPCXpresso-IDE-FAQs/Booting-LPC-Link/m-p/468006).
2. In the IDE flash utility select the LPC1227/301 target and its internal
   flash driver. Load `build/adc-smoke.bin` at base address `0x00000000`,
   verify programming and reset the target to run the firmware. The IDE
   reports the command line it used, which can be reused for subsequent
   flashes. [NXP flash utility documentation](https://community.nxp.com/t5/LPCXpresso-IDE-FAQs/Using-the-command-line-flash-programming-tool/m-p/474743).
3. Confirm that LED2 continues to blink about twice per second after reset.
   With a debugger, also read the first three 32-bit words of `adc_status`
   twice with the CPU running for at least one second between reads. The
   first word should be `0x41444330`, the second should increase and the
   third should stay at zero. Only completed AD0 conversions increment the
   second word. The symbol is at `0x10000000` in the verified build.

## Verification record

On 2026-11-27, the build passed on Ubuntu 26.04.1 x86-64 with Python 3.14.4.
The 768-byte flash image passed all static checks.

```text
SHA-256 f36ebe4cce2575df8668d1655be769e5837a3daad67560a4a4472bf6509bfa2c
```

The board appeared on USB in LPC-Link DFU mode. The vendor installer and
host USB access are pending. Flash verification and the live ADC test are
pending.

[NXP UM10441](https://www.nxp.com/docs/en/user-guide/UM10441.pdf) describes
the flash boot, clocking, GPIO and ADC registers.
The [Rev B schematic](https://www.embeddedartists.com/wp-content/uploads/2018/07/LPCXpressoLPC1200revB.pdf)
identifies LED2 on PIO0_7 and AD0 on PIO0_30.
