#ifndef KCD_SIG_H
#define KCD_SIG_H
/* Find places in WHGame.dll by byte patterns: a pattern is an array of short, -1 = any byte, the first byte must be fixed.
 * Needs memcpy (kcd_rt.h), same() (kcd_same.h), and LOG(...) with log_s / log_u (kcd_log.h). */
#define NSIG(a) (int)(sizeof(a) / sizeof(a[0]))
static BYTE *g_text; static SIZE_T g_text_len;           /* the .text section, set by text_find */
static int text_find(BYTE *base)
{
    IMAGE_NT_HEADERS64 *nt = (IMAGE_NT_HEADERS64 *)(void *)(base + ((IMAGE_DOS_HEADER *)(void *)base)->e_lfanew); IMAGE_SECTION_HEADER *sec = IMAGE_FIRST_SECTION(nt); int i;
    for (i = 0; i < nt->FileHeader.NumberOfSections; i++) if (same(sec[i].Name, ".text\0\0", 8)) { g_text = base + sec[i].VirtualAddress; g_text_len = sec[i].Misc.VirtualSize; }
    if (!g_text) LOG(log_s("no .text section found"));
    return g_text != NULL;
}
/* The one place where the pattern stands. NULL and a log line when there is none or more than one. */
static BYTE *scan1(const short *pat, int n, const char *name)
{
    BYTE *hit = NULL; SIZE_T i; int j, hits = 0;
    if (g_text_len >= (SIZE_T)n) for (i = 0; i <= g_text_len - (SIZE_T)n; i++) {
        if (g_text[i] != (BYTE)pat[0]) continue;
        for (j = 1; j < n && (pat[j] < 0 || g_text[i + j] == (BYTE)pat[j]); j++) ;
        if (j == n) { if (!hits++) hit = g_text + i; }
    }
    if (hits != 1) { LOG(log_s("signature '"); log_s(name); log_s("': "); log_u((ULONGLONG)hits); log_s(" matches (need 1)")); return NULL; }
    return hit;
}
/* Where a 32-bit distance at 'at' points to (the instruction ends right behind it). */
static BYTE *rel32(BYTE *at) { INT32 r; memcpy(&r, at, 4); return at + 4 + r; }
#endif
