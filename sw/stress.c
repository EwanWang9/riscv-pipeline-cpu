/* 压力测试：覆盖 test.c 之外的代码形态
 *   - 乘除法、取余（RV32I 无乘除指令，由 libgcc 软件实现，大量调用和循环）
 *   - switch 跳转表（.rodata 中的地址表 + lw + jalr）
 *   - 函数指针数组（间接调用）
 *   - 冒泡排序（密集的 load/store 与分支，大量 load-use）
 *   - 较深的递归（栈）
 * 返回 0 表示全部通过，非 0 为失败编号。
 */
#include <stdint.h>

#define MMIO32(a) (*(volatile uint32_t *)(uintptr_t)(a))
#define LED       MMIO32(0x80000000u)

static int32_t data[16] = {
    37, -5, 102, 0, 64, -128, 7, 7, 999, -1, 3, 250, -77, 18, 1, 42
};

__attribute__((noinline)) static void bubble_sort(int32_t *a, int n)
{
    for (int i = 0; i < n - 1; ++i)
        for (int j = 0; j < n - 1 - i; ++j)
            if (a[j] > a[j + 1]) {
                int32_t t = a[j];
                a[j] = a[j + 1];
                a[j + 1] = t;
            }
}

__attribute__((noinline)) static uint32_t fib(uint32_t n)
{
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

__attribute__((noinline)) static int classify(int x)
{
    switch (x) {                 /* 分支足够多时编译器会生成跳转表 */
    case 0:  return 11;
    case 1:  return 23;
    case 2:  return 37;
    case 3:  return 41;
    case 4:  return 59;
    case 5:  return 61;
    case 6:  return 73;
    case 7:  return 89;
    default: return -1;
    }
}

static int32_t op_add(int32_t a, int32_t b) { return a + b; }
static int32_t op_sub(int32_t a, int32_t b) { return a - b; }
static int32_t op_mul(int32_t a, int32_t b) { return a * b; }
static int32_t op_div(int32_t a, int32_t b) { return a / b; }

static int32_t (*const ops[4])(int32_t, int32_t) = { op_add, op_sub, op_mul, op_div };

int main(void)
{
    /* 1. 乘除法与取余 */
    volatile int32_t a = 1234567, b = -89;
    if (a * b != -109876463) return 1;
    if (a / b != -13871)     return 2;
    if (a % b != 48)         return 3;
    volatile uint32_t ua = 0xF0000000u, ub = 7u;
    if (ua / ub != 0x22492492u || ua % ub != 2u) return 4;

    /* 2. 排序 */
    bubble_sort(data, 16);
    for (int i = 0; i < 15; ++i)
        if (data[i] > data[i + 1]) return 5;
    if (data[0] != -128 || data[15] != 999) return 6;

    /* 3. 跳转表 */
    static const int expect[9] = {11, 23, 37, 41, 59, 61, 73, 89, -1};
    for (volatile int i = 0; i < 9; ++i)
        if (classify(i) != expect[i]) return 7;

    /* 4. 函数指针 */
    if (ops[0](100, 23) != 123 || ops[1](100, 23) != 77 ||
        ops[2](100, 23) != 2300 || ops[3](100, 23) != 4) return 8;

    /* 5. 递归 */
    if (fib(15) != 610) return 9;

    /* 6. 累加校验：把以上结果混合起来 */
    uint32_t h = 2166136261u;                      /* FNV-1a */
    for (int i = 0; i < 16; ++i) {
        h ^= (uint32_t)data[i];
        h *= 16777619u;
    }
    if (h != 0x37516984u) return 10;

    LED = 0x0FF0u;
    return 0;
}
