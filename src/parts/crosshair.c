/* CrosshairCheck */
#define X (-1)
static const short SIG_CROSS[]  = { 0x48,0x89,0x5c,0x24,0x10, 0x48,0x89,0x74,0x24,0x18, 0x48,0x89,0x7c,0x24,0x20, 0x55, 0x48,0x8b,0xec, 0x48,0x81,0xec,0x80,0x00,0x00,0x00, 0x48,0x8b,0xd9,
    0xe8,X,X,X,X, 0x48,0x8b,0x0d,X,X,X,X, 0x48,0x8b,0x01, 0xff,0x90,X,X,0x00,0x00, 0x83,0xbb,0x80,0x00,0x00,0x00,0x00 };                                      /* 0x3e5054: C_PlayerInteractor update */
#undef X
/* -- crosshair: the search for the object under the crosshair (rays and a box query in the physics world), at most every 12 ms. -- */
static volatile LONG g_cross_on; static double g_cross_t; void *cross_tramp; static int g_cross_ok;
int cross_decide(void) { double t = now(); g_tid_main = GetCurrentThreadId(); if (g_cross_on && t - g_cross_t < 12 && t >= g_cross_t) return 0; g_cross_t = t; return 1; }
void cross_stub(void);
#ifndef _MSC_VER                    /* Microsoft's compiler has no assembler in C files: the same code is in crosshair.asm */
__asm__(".globl cross_stub\n.seh_proc cross_stub\ncross_stub:\n push %rcx\n .seh_stackalloc 8\n push %rdx\n .seh_stackalloc 8\n push %r8\n .seh_stackalloc 8\n push %r9\n .seh_stackalloc 8\n sub $0x38,%rsp\n .seh_stackalloc 0x38\n .seh_endprologue\n movups %xmm1,0x20(%rsp)\n call cross_decide\n movups 0x20(%rsp),%xmm1\n test %eax,%eax\n jz 1f\n"
        " add $0x38,%rsp\n pop %r9\n pop %r8\n pop %rdx\n pop %rcx\n jmp *cross_tramp(%rip)\n1: add $0x38,%rsp\n pop %r9\n pop %r8\n pop %rdx\n pop %rcx\n ret\n.seh_endproc\n");
#endif
static void crosshair_set(int on)
{
    static int looked;
    if (!looked && on) {
        BYTE *a, t[24]; void *back; int i; looked = 1; a = g_text ? scan1(SIG_CROSS, NSIG(SIG_CROSS), "crosshair check") : NULL;
        if (a) { for (i = 0; i < 5; i++) t[i] = (BYTE)SIG_CROSS[i]; t[5] = 0xff; t[6] = 0x25; put32(t + 7, 0); back = a + 5; memcpy(t + 11, &back, 8); cross_tramp = emit(t, 19); if (cross_tramp) g_cross_ok = patch5(a, 0xe9, jump_to((void *)cross_stub)); }
    }
    g_cross_on = on && g_cross_ok; feature_log("crosshair check", g_cross_on, on && !g_cross_ok ? "code not found, like the game" : NULL);
}
