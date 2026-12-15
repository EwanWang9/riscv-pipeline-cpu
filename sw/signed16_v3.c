/*
 * Basys3 | 16 项互动演示。make -C sw APP=signed16_v3
 * SW15..12 选功能。A = SW11..6，B = SW5..0。
 * 两个 6 位输入均用原码，符号位分别为 SW11、SW5。两种零等价。
 * U18 始终复位。模式 7 下键恢复 A，模式 8 同时按住左右键看平均值。
 * 默认配套新版 board_seg7.v。原版硬件可用 make -C sw APP=signed16_v3 CPPFLAGS=-DSTOCK_SEG7。
 */
#include <stdint.h>

#define REG(a) (*(volatile uint32_t *)(uintptr_t)(a))
#define LED   REG(0x80000000u)
#define SW    REG(0x80000004u)
#define SEG   REG(0x80000008u)
#define BTN   REG(0x8000000cu)
#define CYCLE REG(0x80000018u)
enum { U=1, D=2, L=4, R=8, MS=50000u, SECOND=50000000u };
enum { DASH=0xeeeeu };
#ifdef STOCK_SEG7
/* 不改硬件的显示约定：0 开头为非负，F 开头为负数。 */
enum { NONNEG=0x0000u, NEGATIVE=0xf000u };
#else
/* 新版显示驱动在首位把 F 译为空白、E 译为负号。 */
enum { NONNEG=0xf000u, NEGATIVE=0xe000u };
#endif
static unsigned page;

static int read6(unsigned raw)
{
    int mag = (int)(raw & 31u);
    return (raw & 32u) ? -mag : mag;
}
static unsigned absolute(int x) { return (unsigned)(x < 0 ? -x : x); }
static unsigned code6(int x) { return absolute(x) | (x < 0 ? 32u : 0u); }

/* 高位为符号，剩下三位是十进制。映射规则见 board_seg7.v。 */
static unsigned decimal(int x)
{
    unsigned n = absolute(x);
    unsigned digits = x < 0 ? NEGATIVE : NONNEG;
    if (n > 999u) return DASH;
    while (n >= 100) { n -= 100; digits += 0x100u; }
    while (n >= 10)  { n -= 10;  digits += 0x10u; }
    return digits + n;
}
static void output(unsigned low, unsigned digits)
{
    LED = (page << 12) | (low & 4095u);
    SEG = digits;
}
static void show(int value, unsigned low)
{
    output(low, decimal(value));
}

/* 0..6。LED 的算术结果使用 12 位原码。逻辑操作逐位处理原始 6 位。 */
static void calculator(unsigned x, unsigned y, unsigned buttons)
{
    int a = read6(x), b = read6(y), result;
    unsigned raw;
    switch (page) {
    case 0: result = a+b; break;
    case 1: result = a-b; break;
    case 2: result = a*b; break;
    case 3:
        if (b == 0) { output(0, DASH); return; }
        result = (buttons & D) ? a%b : a/b;
        break;
    default:
        raw = page == 4 ? (x & y) : page == 5 ? (x | y) : (x ^ y);
        show(read6(raw), raw);
        return;
    }
    show(result, (result < 0 ? 2048u : 0u) | absolute(result));
}

/* 7。左右键每次移动一位，移出 5 位的部分丢弃。下键将当前值恢复为 A。 */
static void shift_lab(int a, unsigned key, unsigned buttons, unsigned enter)
{
    static int value, previous;
    if (enter || a != previous || (buttons & D)) {
        value = a;
    } else {
        unsigned mag = absolute(value);
        if ((key & (L | R)) == L) mag = (mag << 1) & 31u;
        if ((key & (L | R)) == R) mag >>= 1;
        value = value < 0 ? -(int)mag : (int)mag;
    }
    previous = a;
    show(value, code6(value));
}

/* 8、9 共用数据，LD0～LD7 分别代表八个位置。排序只改副本。 */
enum { CAPACITY = 8 };
static int8_t samples[CAPACITY], sorted[CAPACITY];
static unsigned count, index9;

/* 8。输入 B。上键按下沿保存一次，满后拒绝新值。按住左右键看平均值，松开显示 B。 */
static void record(int b, unsigned key, unsigned buttons)
{
    unsigned view = buttons & (L | R);
    if (!view) {
        if (key & D) count = 0;
        else if ((key & U) && count < CAPACITY) samples[count++] = (int8_t)b;
    }
    unsigned used = (1u << count) - 1u;
    if (!view) { show(b, used); return; }
    if (!count) { output(0, DASH); return; }
    int low = 31, high = -31, sum = 0;
    for (unsigned i=0; i<count; ++i) {
        int v = samples[i];
        if (v < low) low = v;
        if (v > high) high = v;
        sum += v;
    }
    if (view == (L | R)) show(sum / (int)count, used);  /* 有符号整数除法，向零截断 */
    else show((buttons & L) ? low : high, used);
}
static void browse(unsigned enter, unsigned key)
{
    static unsigned descending;
    if (!count) { output(0,DASH); return; }
    if (enter || (key & U)) {
        for (unsigned i=0; i<count; ++i) sorted[i] = samples[i];
        for (unsigned n=count; n>1; --n)
            for (unsigned i=1; i<n; ++i) {
                if (sorted[i-1] > sorted[i]) {
                    int8_t t = sorted[i-1];
                    sorted[i-1] = sorted[i];
                    sorted[i] = t;
                }
            }
        index9 = descending = 0;
    }
    if (key & D) { descending ^= 1u; index9 = 0; }
    if (key & R) index9 = (index9+1 == count) ? 0 : index9+1;
    if (key & L) index9 = index9 ? index9-1 : count-1;
    show(sorted[descending ? count-1-index9 : index9],
         (1u << index9) | (descending ? 0x800u : 0));
}

/* 10 秒表，11 倒计时。以秒为单位累计，保留暂停时不足一秒的部分。 */
static void timer(unsigned input, unsigned key, unsigned enter, uint32_t now)
{
    static unsigned seconds, active, configured, finished;
    static uint32_t prev, part;
    if (enter || (key & D)) {
        seconds = active = configured = finished = part = 0;
        prev = now;
    }
    if (page == 11 && !configured) {
        if (input > 999) { output(0,DASH); return; }
        seconds = input;
    }
    if (active) {
        part += now-prev;
        while (part >= SECOND && active) {
            part -= SECOND;
            if (page == 10) ++seconds;
            else --seconds;
            if ((page == 10 && seconds == 999) || (page == 11 && !seconds)) {
                active = 0;
                finished = 1;
            }
        }
    }
    prev = now;
    if ((key & U) && !finished && (page == 10 || seconds)) {
        active ^= 1u;
        configured = 1;
    }
    show((int)seconds, finished ? ((now >> 24) & 1u ? 4095u : 0u) : active);
}

/* 12。低 12 灯的三种动态效果。 */
static void lights(unsigned input, unsigned key, unsigned enter, uint32_t now)
{
    static unsigned pos, left, rate;
    static uint32_t last;
    static const uint16_t periods[] = {800,400,200,100,50};
    if (enter) { pos = 0; left = 1; rate = 2; last = now; }
    if (key & L) left = 1;
    if (key & R) left = 0;
    if ((key & U) && rate < 4) ++rate;
    if ((key & D) && rate) --rate;
    unsigned ms = periods[rate];
    if (now-last >= ms*MS) {
        last = now;
        pos = (pos + (left ? 1u : 11u)) % 12u;
    }
    unsigned mask = 1u << pos;
    if (input & 2u) mask |= 1u << (11-pos);
    else if (input & 1u) mask = (mask << 1)-1;
    show((int)ms,mask);
}

/* 13。先把原码解为有符号整数，再比较。两个零相等。 */
static void compare_ab(int a, int b)
{
    int order = (a > b) - (a < b);
    show(order, 1u << (order + 1));  /* LD2 大于，LD1 等于，LD0 小于 */
}

static uint32_t mix(uint32_t t)
{
    t ^= t << 13;
    t ^= t >> 17;
    return t ^ (t << 5);
}

/* 14。独占全部 LED，避免功能编号 1110 让最左灯常亮。 */
static void guess(int a, unsigned key, unsigned enter, uint32_t now)
{
    static int target, previous;
    static unsigned hint;
    if (enter || (key & U)) {
        target = (int)(mix(now) % 63u) - 31;
        hint = 0;
    } else if (key & R) {
        hint = a < target ? 0x0001u : a > target ? 0x8000u : 0xffffu;
    } else if (a != previous) {
        hint = 0;
    }
    previous = a;
    LED = hint;
    SEG = decimal(a);
}

/* 15。先等待低 12 灯全亮，再按左键。记录 0..999 ms。 */
static void reaction(unsigned key, unsigned buttons, unsigned enter, uint32_t now)
{
    enum { IDLE, WAIT, GO, DONE, EARLY, LATE };
    static unsigned phase, score, best, have_best;
    static uint32_t start, delay;
    if (enter) phase = IDLE;
    if (key & R) {
        phase = WAIT; start = now;
        delay = SECOND + mix(now) % (2u*SECOND);
    }
    if (phase == WAIT) {
        if (buttons & L) phase = EARLY;
        else if (now-start >= delay) {
            phase = GO;
            output(4095,NONNEG);
            start = CYCLE;
            return;
        }
    } else if (phase == GO) {
        if (now-start >= SECOND) phase = LATE;
        else if (key & L) {
            score = (now-start)/MS;
            if (!have_best || score < best) best = score;
            have_best = 1; phase = DONE;
        }
    }
    if ((buttons & D) && phase != GO && phase != WAIT) {
        output(0x800u,have_best ? decimal((int)best) : DASH);
        return;
    }
    switch (phase) {
    case WAIT: show(0,1); break;
    case GO:   show(0,4095); break;
    case DONE: show((int)score,2); break;
    case EARLY: output(4,DASH); break;
    case LATE:  output(8,DASH); break;
    default:   show(0,0);
    }
}

#ifndef HOST_TEST
int main(void)
{
    unsigned old = 16, previous = 0;
    for (;;) {
        unsigned switches = SW & 0xffffu, keys = BTN & 15u;
        uint32_t now = CYCLE;
        page = switches >> 12;
        unsigned x = (switches >> 6) & 63u, y = switches & 63u;
        unsigned enter = page != old;
        unsigned key = enter ? 0u : (keys & ~previous);
        previous = keys;
        old = page;
        switch (page) {
        case 7: shift_lab(read6(x),key,keys,enter); break;
        case 8: record(read6(y),key,keys); break;
        case 9: browse(enter,key); break;
        case 10: case 11: timer(switches & 1023u,key,enter,now); break;
        case 12: lights(y,key,enter,now); break;
        case 13: compare_ab(read6(x),read6(y)); break;
        case 14: guess(read6(x),key,enter,now); break;
        case 15: reaction(key,keys,enter,now); break;
        default: calculator(x,y,keys); break;
        }
    }
}
#endif
