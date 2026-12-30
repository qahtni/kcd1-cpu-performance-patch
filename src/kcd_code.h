#ifndef KCD_CODE_H
#define KCD_CODE_H
/* Change game code while the game runs it. Needs memcpy (kcd_rt.h), same() (kcd_same.h) and the plugin's g_base (WHGame.dll).
 * Changed pages stay writable: a second mod that patches the same page at that moment would crash if it were locked again under
 * its hands (~/docs/kcd1-shared-bugs.md). */
#include "kcd_le32.h"
#include "kcd_near.h"
#ifdef _MSC_VER
#include <intrin.h>
static void swap2(void *p, SHORT v) { _InterlockedExchange16((volatile SHORT *)p, v); }
#else
static void swap2(void *p, SHORT v) { __atomic_exchange_n((volatile SHORT *)p, v, __ATOMIC_SEQ_CST); }
#endif
/* n <= 8 bytes of code in one store, so that a thread that runs them meets the old or the new code, never a mix. The bytes around them stay as they
 * are, also when another mod changes them at the same moment. Across two cache lines one store is not safe: a thread that comes by then waits in a jump
 * to itself until the rest is in; if the bytes that differ lie in one line, only they are written, again in one store. Not covered: a place that begins on
 * the last byte of a line and gets another first byte, because the jump itself is split there: change such a place before the code runs. 0 = nothing changed. */
static int code_set(BYTE *site, const BYTE *b, int n)
{
    BYTE *p; LONG64 was, now; DWORD old; int i, a = 0, z = n;
    if (n < 1 || n > 8 || !VirtualProtect(site, (SIZE_T)n, PAGE_EXECUTE_READWRITE, &old)) return 0;
    while (z > a && site[z - 1] == b[z - 1]) z--;
    while (a < z && site[a] == b[a]) a++;
    if (a == z) return 1;                                                     /* already so */
    p = (BYTE *)((ULONG_PTR)(site + a) & ~(ULONG_PTR)7);
    if (site + z > p + 8) p = site + a;                                       /* not inside one aligned block of 8 */
    if (((ULONG_PTR)p & 63) > 56) p = (BYTE *)(((ULONG_PTR)p & ~(ULONG_PTR)63) + 56);   /* the last 8 bytes of the line */
    if (site + z <= p + 8) {
        if (!VirtualProtect(p, 8, PAGE_EXECUTE_READWRITE, &old)) return 0;
        do { was = *(volatile LONG64 *)(void *)p; now = was; memcpy((BYTE *)&now + (site + a - p), b + a, (size_t)(z - a)); }
        while (InterlockedCompareExchange64((volatile LONG64 *)(void *)p, now, was) != was);
    } else {
        swap2(site, (SHORT)0xFEEB); FlushInstructionCache(GetCurrentProcess(), site, 2); Sleep(2);
        for (i = 2; i < n; i++) ((volatile BYTE *)site)[i] = b[i];
        FlushInstructionCache(GetCurrentProcess(), site, (SIZE_T)n);
        swap2(site, (SHORT)(b[0] | b[1] << 8));
    }
    FlushInstructionCache(GetCurrentProcess(), site, (SIZE_T)n); return 1;
}
/* A call (E8) or jmp (E9) over 5 bytes that the caller has checked. 0 = 'to' is NULL or out of reach, or no write access: nothing changed. */
static int patch5(BYTE *site, BYTE op, BYTE *to)
{
    BYTE b[5]; INT64 d = (INT64)(ULONG_PTR)to - (INT64)(ULONG_PTR)(site + 5);
    if (!to || d != (INT32)d) return 0;
    b[0] = op; put32(b + 1, d); return code_set(site, b, 5);
}
/* One page of our own near WHGame.dll for small pieces of code and data. KCD_STUB_FIRST: bytes at its start that the plugin places itself. */
#ifndef KCD_STUB_FIRST
#define KCD_STUB_FIRST 0
#endif
static BYTE *g_stub_page; static int g_stub_used = KCD_STUB_FIRST;
static BYTE *stub_page(void)
{
    DWORD old, size = ((IMAGE_NT_HEADERS64 *)(void *)(g_base + ((IMAGE_DOS_HEADER *)(void *)g_base)->e_lfanew))->OptionalHeader.SizeOfImage; BYTE *p;
    if (g_stub_page) return g_stub_page;
    p = alloc_near(g_base + size);
    if (p && (p < g_base ? (ULONG_PTR)(g_base + size - p) : (ULONG_PTR)(p + 0x1000 - g_base)) > 0x7fffff00u) { VirtualFree(p, 0, MEM_RELEASE); return NULL; }   /* every place in the DLL has to reach every byte of the page */
    if (p && VirtualProtect(p, 0x1000, PAGE_EXECUTE_READWRITE, &old)) g_stub_page = p;
    return g_stub_page;
}
static BYTE *emit(const void *b, int n)                  /* a copy of n bytes in that page, 16-byte aligned; NULL = no room */
{
    BYTE *p; if (!stub_page() || g_stub_used + n > 0x1000) return NULL;
    p = g_stub_page + g_stub_used; memcpy(p, b, (size_t)n); g_stub_used = (g_stub_used + n + 15) & ~15; return p;
}
static void jump_write(BYTE *at, void *to) { at[0] = 0xff; at[1] = 0x25; put32(at + 2, 0); memcpy(at + 6, &to, 8); }   /* jmp to any address, 14 bytes */
static BYTE *jump_to(void *to) { BYTE b[14]; jump_write(b, to); return emit(b, 14); }
#endif
