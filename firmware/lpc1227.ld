ENTRY(Reset_Handler)

MEMORY
{
    FLASH (rx) : ORIGIN = 0x00000000, LENGTH = 128K
    RAM (rwx)  : ORIGIN = 0x10000000, LENGTH = 8K
}

_stack_top = ORIGIN(RAM) + LENGTH(RAM);

SECTIONS
{
    .vectors :
    {
        LONG(_stack_top)
        LONG(Reset_Handler | 1)
        LONG(Default_Handler | 1)
        LONG(Default_Handler | 1)
        LONG(0)
        LONG(0)
        LONG(0)
        /* UM10441: the first eight vector words must sum to zero mod 2^32. */
        LONG(0 - (_stack_top + (Reset_Handler | 1) + 2 * (Default_Handler | 1)))
        LONG(0) LONG(0) LONG(0)
        LONG(Default_Handler | 1) /* SVCall */
        LONG(0) LONG(0)
        LONG(Default_Handler | 1) /* PendSV */
        LONG(Default_Handler | 1) /* SysTick */
        . = ALIGN(4);
    } > FLASH

    .text :
    {
        KEEP(*(.text.Default_Handler))
        *(.text .text.*)
        *(.rodata .rodata.*)
        . = ALIGN(4);
    } > FLASH

    .crp 0x2fc :
    {
        LONG(0xffffffff)
    } > FLASH

    .data (NOLOAD) :
    {
        *(.data .data.*)
    } > RAM

    .bss (NOLOAD) :
    {
        _bss_start = .;
        KEEP(*(.bss.adc_status))
        *(.bss .bss.* COMMON)
        . = ALIGN(4);
        _bss_end = .;
    } > RAM
}

ASSERT(_bss_end <= _stack_top - 256, "Insufficient stack space")
ASSERT(SIZEOF(.data) == 0, "Startup supports only zero-initialized globals")
