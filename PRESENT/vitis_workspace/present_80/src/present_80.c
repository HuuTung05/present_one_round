#include <stdint.h>
#include "xil_printf.h"
#include "xil_io.h"
#include "xparameters.h"

#if defined(XPAR_PRESENT_RND_IP_0_S_AXI_BASEADDR)
#define PRESENT_BASE XPAR_PRESENT_RND_IP_0_S_AXI_BASEADDR
#elif defined(XPAR_PRESENT_RND_IP_0_BASEADDR)
#define PRESENT_BASE XPAR_PRESENT_RND_IP_0_BASEADDR
#else
#define PRESENT_BASE 0x44A00000U
#endif

#define REG_BLK_IN_LO   (PRESENT_BASE + 0x00U)
#define REG_BLK_IN_HI   (PRESENT_BASE + 0x04U)
#define REG_RKEY_LO     (PRESENT_BASE + 0x08U)
#define REG_RKEY_HI     (PRESENT_BASE + 0x0CU)
#define REG_CTRL        (PRESENT_BASE + 0x10U)
#define REG_STATUS      (PRESENT_BASE + 0x14U)
#define REG_BLK_OUT_LO  (PRESENT_BASE + 0x18U)
#define REG_BLK_OUT_HI  (PRESENT_BASE + 0x1CU)

static const uint8_t SBOX[16] = {
    0xC, 0x5, 0x6, 0xB, 0x9, 0x0, 0xA, 0xD,
    0x3, 0xE, 0xF, 0x8, 0x4, 0x7, 0x1, 0x2
};

static uint64_t present_round_sw(uint64_t block_in, uint64_t round_key)
{
    const uint64_t state = block_in ^ round_key;
    uint64_t s_out = 0;
    uint64_t p_out = 0;

    for (unsigned nib = 0; nib < 16; ++nib) {
        const uint8_t v = (state >> (4U * nib)) & 0xFU;
        s_out |= (uint64_t)SBOX[v] << (4U * nib);
    }

    for (unsigned i = 0; i < 63; ++i) {
        const uint64_t bit_val = (s_out >> i) & 1ULL;
        const unsigned dst = (16U * i) % 63U;
        p_out |= bit_val << dst;
    }

    return p_out | (s_out & (1ULL << 63));
}

static int present_round_hw(uint64_t block_in, uint64_t round_key,
                            uint64_t *result)
{
    Xil_Out32(REG_BLK_IN_LO, (uint32_t)block_in);
    Xil_Out32(REG_BLK_IN_HI, (uint32_t)(block_in >> 32));
    Xil_Out32(REG_RKEY_LO, (uint32_t)round_key);
    Xil_Out32(REG_RKEY_HI, (uint32_t)(round_key >> 32));

    Xil_Out32(REG_CTRL, 1U);

    for (unsigned poll = 0; poll < 100000U; ++poll) {
        if (Xil_In32(REG_STATUS) & 1U) {
            const uint32_t lo = Xil_In32(REG_BLK_OUT_LO);
            const uint32_t hi = Xil_In32(REG_BLK_OUT_HI);
            *result = ((uint64_t)hi << 32) | lo;
            return 0;
        }
    }

    return -1;
}

static void print_hex64(uint64_t value)
{
    static const char digits[] = "0123456789ABCDEF";
    char buffer[17];

    for (unsigned i = 0; i < 16; ++i)
        buffer[i] = digits[(value >> (60U - 4U * i)) & 0xFU];

    buffer[16] = '\0';
    xil_printf("%s", buffer);
}

int main(void)
{
    static const struct {
        uint64_t block;
        uint64_t round_key;
        uint64_t expected;
    } vectors[] = {
        {0x0000000000000000ULL, 0x0000000000000000ULL, 0xFFFFFFFF00000000ULL},
        {0x0123456789ABCDEFULL, 0x0000000000000000ULL, 0x9B70E16C32E559A6ULL},
        {0x0123456789ABCDEFULL, 0xFEDCBA9876543210ULL, 0x00000000FFFF0000ULL},
        {0x0123456789ABCDEFULL, 0x0F1E2D3C4B5A6978ULL, 0xA90F90DB3C6A741DULL},
        {0x9555555555555555ULL, 0x0000000000000000ULL, 0x8000800080000000ULL}
    };

    int failures = 0;

    xil_printf("--- PRESENT-80 Single Round HW vs SW Test ---\r\n");

    for (unsigned i = 0; i < sizeof vectors / sizeof vectors[0]; ++i) {
        uint64_t hw = 0;
        const uint64_t sw = present_round_sw(vectors[i].block,
                                             vectors[i].round_key);

        if (present_round_hw(vectors[i].block, vectors[i].round_key, &hw) != 0) {
            xil_printf("Case %d: TIMEOUT waiting for DONE\r\n", (int)i + 1);
            return 1;
        }

        const int pass = hw == sw && hw == vectors[i].expected;

        xil_printf("Case %d: HW=", (int)i + 1);
        print_hex64(hw);
        xil_printf(" | SW=");
        print_hex64(sw);
        xil_printf(" | Expected=");
        print_hex64(vectors[i].expected);
        xil_printf(" -> %s\r\n", pass ? "PASS" : "FAIL");

        failures += !pass;
    }

    xil_printf("Failures: %d\r\n", failures);
    return failures != 0;
}
