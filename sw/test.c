/* RV32I 裸机测试。地址约定见项目 docs/memory_map.md。 */
#include <stdint.h>

#define MMIO32(address) (*(volatile uint32_t *)(uintptr_t)(address))
#define LED             MMIO32(0x80000000u)
#define SEG             MMIO32(0x80000008u)

_Static_assert(sizeof(uint32_t) == 4, "This program requires 32-bit words");

/* 带初值的可写数据由 dmem.mem 预装；常量表也必须在 DMEM。 */
volatile uint32_t seed = 7u;
static const uint32_t table[4] = {2u, 4u, 6u, 8u};
volatile int8_t signed_byte = -5;
volatile uint8_t unsigned_byte = 250u;
volatile int16_t signed_half = -1234;
volatile uint16_t unsigned_half = 60000u;

/* 这些对象位于 .bss，start.S 必须先将其清零。 */
volatile uint32_t result;
volatile uint32_t test_stage;
volatile uint32_t work[4];
volatile uint8_t byte_slot;
volatile uint16_t half_slot;

/* volatile 读取让测试确实访问常量表，避免整张表被常量折叠。 */
__attribute__((noinline))
static uint32_t sum_table(const volatile uint32_t *values, uint32_t count)
{
    uint32_t sum = 0u;
    for (uint32_t i = 0u; i < count; ++i) {
        sum += values[i];
    }
    return sum;
}

/* 返回后仍需使用 saved，验证递归调用、返回地址和栈。 */
__attribute__((noinline))
static uint32_t recursive_sum(uint32_t n)
{
    volatile uint32_t saved = n;
    if (n == 0u) {
        return 0u;
    }
    return saved + recursive_sum(n - 1u);
}

int main(void)
{
    /* 返回值由 start.S 写入 EXIT：0 通过，非 0 是失败编号。 */
    if (result != 0u || test_stage != 0u || work[3] != 0u ||
        byte_slot != 0u || half_slot != 0u) {
        return 1;                       /* .bss 清零失败 */
    }

    test_stage = 2u;
    if (seed != 7u || sum_table(table, 4u) != 20u) {
        return 2;                       /* .data / .rodata 或 lw 失败 */
    }

    test_stage = 3u;
    if ((int32_t)signed_byte != -5 || (uint32_t)unsigned_byte != 250u ||
        (int32_t)signed_half != -1234 || (uint32_t)unsigned_half != 60000u) {
        return 3;                       /* lb/lbu/lh/lhu 或扩展失败 */
    }

    test_stage = 4u;
    work[0] = seed + 5u;
    work[1] = work[0] ^ 0x55u;
    work[2] = (work[1] << 3u) >> 3u;
    work[3] = (work[2] & 0x0fu) | 0x80u;
    if (work[0] != 12u || work[1] != 0x59u ||
        work[2] != 0x59u || work[3] != 0x89u) {
        return 4;                       /* 运算或整字读写失败 */
    }

    test_stage = 5u;
    byte_slot = 0xa5u;
    half_slot = 0x5aa5u;
    if (byte_slot != 0xa5u || half_slot != 0x5aa5u) {
        return 5;                       /* sb/sh 或读回失败 */
    }

    test_stage = 6u;
    if ((int32_t)signed_byte >= 0 || (uint32_t)unsigned_byte <= 200u ||
        ((int32_t)signed_half >> 2) != -309) {
        return 6;                       /* 比较或算术右移失败 */
    }

    test_stage = 7u;
    if (recursive_sum(10u) != 55u) {
        return 7;                       /* 函数调用 / 栈 / 分支失败 */
    }

    result = seed + sum_table(table, 4u) + recursive_sum(10u);
    if (result != 82u) {
        return 8;
    }

    test_stage = 0x600du;
    LED = 0x00ffu;                      /* 成功时点亮低 8 个 LED */
    SEG = result;                       /* EXIT 随后会覆盖数码管显示 */
    return 0;
}
