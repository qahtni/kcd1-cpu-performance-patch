/* CompassMarks */
#define X (-1)
static const short SIG_MARK[]   = { 0x0f,0x28,0xc4, 0xf3,0x0f,0x5c,0x43,0x40, 0x0f,0x5a,0xc8, 0x41,0x0f,0x54,0xce, 0x66,0x0f,0x5a,0xc1, 0x41,0x0f,0x2f,0xc7, 0x0f,0x83 };   /* 0x32f227: |distance - distance sent last| >= 1 */
#undef X
/* -- compass: every mark whose distance changed by 1 m is sent to the Flash interface again (a script call each). Here the change counts min(1, 33.3 m / distance)
 *    times, so marks up to 33 m away stay as they are and one 300 m away is sent every 9 m. -- */
static float *g_mark_k; static int g_mark_ok;
static void compass_set(int on)
{
    static int looked;
    if (!looked && on) {
        static const BYTE CODE[33] = { 0xf3,0x0f,0x5c,0x43,0x40, 0xf3,0x0f,0x10,0x0d,0,0,0,0, 0xf3,0x0f,0x5e,0xcc, 0xf3,0x0f,0x5d,0x0d,0,0,0,0, 0xf3,0x0f,0x59,0xc1, 0xc3 };   /* xmm0 -= [rbx+40h]; xmm1 = min(k / xmm4, 1); xmm0 *= xmm1 (the game overwrites xmm1 next) */
        BYTE *a, *c, *one; float f1 = 1.0f, k = 1e30f; looked = 1; a = g_text ? scan1(SIG_MARK, NSIG(SIG_MARK), "compass mark distance") : NULL;
        if (a) { g_mark_k = (float *)(void *)emit(&k, 4); one = emit(&f1, 4); c = emit(CODE, 30);
            if (g_mark_k && one && c) { put32(c + 9, (BYTE *)g_mark_k - (c + 13)); put32(c + 21, one - (c + 25)); g_mark_ok = patch5(a + 3, 0xe8, c); } }
    }
    if (g_mark_ok) *(volatile float *)g_mark_k = on ? 33.333f : 1e30f;
    feature_log("compass marks", on && g_mark_ok, on && !g_mark_ok ? "code not found, like the game" : NULL);
}
