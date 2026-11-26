#include <stdint.h>

#define REG32(address) (*(volatile uint32_t *)(address))
#define BIT(n) (UINT32_C(1) << (n))

#define SYSAHBCLKCTRL REG32(0x40048080)
#define PDRUNCFG      REG32(0x40048238)
#define IOCON_PIO0_7  REG32(0x40044064)
#define IOCON_PIO0_30 REG32(0x400440b4)
#define GPIO0_CLR     REG32(0x50000010)
#define GPIO0_NOT     REG32(0x50000014)
#define GPIO0_DIR     REG32(0x50000020)
#define WDT_MODE      REG32(0x40004000)
#define WDT_FEED      REG32(0x40004008)
#define ADC_CR        REG32(0x40020000)
#define ADC_INTEN     REG32(0x4002000c)
#define ADC_DR0       REG32(0x40020010)
#define SYST_CSR      REG32(0xe000e010)
#define SYST_RVR      REG32(0xe000e014)
#define SYST_CVR      REG32(0xe000e018)

#define LED           BIT(7)
#define ADC_DONE      BIT(31)
#define ADC_CONFIG    (BIT(0) | (UINT32_C(5) << 8)) /* AD0, 12 MHz / 6 */
#define ADC_START     BIT(24)

volatile struct {
    uint32_t magic;
    uint32_t completed;
    uint32_t timeouts;
    uint32_t last_sample;
} adc_status;

extern uint32_t _bss_start, _bss_end;

__attribute__((noreturn)) void Default_Handler(void)
{
    for (;;) {
    }
}

__attribute__((noreturn)) void Reset_Handler(void)
{
    /* The LPC122x boot ROM can leave the watchdog enabled. */
    SYSAHBCLKCTRL |= BIT(15);
    WDT_MODE = 0;
    WDT_FEED = 0xaa;
    WDT_FEED = 0x55;

    for (uint32_t *dst = &_bss_start; dst < &_bss_end; ++dst) {
        *dst = 0;
    }

    SYSAHBCLKCTRL |= BIT(31) | BIT(16) | BIT(14);
    IOCON_PIO0_7 = 0;                 /* GPIO, LED2 on the Rev B board */
    GPIO0_CLR = LED;
    GPIO0_DIR |= LED;
    IOCON_PIO0_30 = 3;                /* AD0, analog mode, pull-up disabled */
    PDRUNCFG &= ~(BIT(4) | BIT(3));    /* Power ADC and BOD */
    ADC_INTEN = 0;
    ADC_CR = ADC_CONFIG;

    /* Poll SysTick at 100 Hz using the 12 MHz reset clock. */
    SYST_RVR = 120000 - 1;
    SYST_CVR = 0;
    SYST_CSR = BIT(2) | BIT(0);
    while ((SYST_CSR & BIT(16)) == 0) {
    }

    adc_status.magic = UINT32_C(0x41444330);
    unsigned completed_since_toggle = 0;
    for (;;) {
        (void)ADC_DR0;                 /* Clear any previous DONE */
        ADC_CR = ADC_CONFIG | ADC_START;
        uint32_t result;
        do {
            result = ADC_DR0;
        } while ((result & ADC_DONE) == 0 && (SYST_CSR & BIT(16)) == 0);
        ADC_CR = ADC_CONFIG;

        if ((result & ADC_DONE) == 0) {
            ++adc_status.timeouts;
            completed_since_toggle = 0;
            GPIO0_CLR = LED;
            continue;
        }

        adc_status.last_sample = (result >> 6) & UINT32_C(0x3ff);
        ++adc_status.completed;
        if (++completed_since_toggle == 25) {
            GPIO0_NOT = LED;
            completed_since_toggle = 0;
        }
        while ((SYST_CSR & BIT(16)) == 0) {
        }
    }
}
