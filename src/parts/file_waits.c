/* NoFileWaits */
/* -- files: CCryPak keeps one table of open files behind one read/write lock. FReadRaw and FReadRawAll hold it as a reader for the whole read, and the first read of a
 *    compressed file unpacks all of it; opening and closing any file needs the lock as a writer. So while the sound thread unpacks a big file (0.1 s and more), the
 *    render thread cannot open a small shader file and the picture stands still. Here the file is unpacked before the lock is taken: the table is only locked to look up
 *    the file and to take a reference, then the game's own CCachedFileData::GetData does the work (it has a lock per file and per archive). The read that follows finds the data ready. -- */
#define X (-1)
static const short SIG_FREAD[] = { 0x48,0x8d,0x5e,0x10, 0xf3,0x0f,0x11,0x44,0x24,X, 0x48,0x8b,0xcb, 0x48,0x8d,0x7b,0x10, 0xe8,X,X,X,X, 0x84,0xc0, 0x74,X, 0xf0,0xff,0x03, 0x48,0x8b,0xcf, 0xff,0x15,X,X,X,X,
    0x4c,0x8b,0x4e,0x58, 0x48,0xb8,0xab,0xaa,0xaa,0xaa,0xaa,0xaa,0xaa,0x2a, 0x48,0x8b,0x4e,0x60, 0x48,0x8b,0xac,0x24,0x80,0x00,0x00,0x00, 0x49,0x2b,0xc9, 0x48,0xf7,0xe9, 0x4c,0x8d,0x45,0xff };   /* 0x237066, in CCryPak::FReadRaw: read lock at +10h, open files at +58h..+60h */
static const short SIG_FREADALL[] = { 0x48,0x8d,0x5e,0x10, 0xf3,0x0f,0x11,0x44,0x24,X, 0x48,0x8b,0xcb, 0x48,0x8d,0x7b,0x10, 0xe8,X,X,X,X, 0x84,0xc0, 0x74,X, 0xf0,0xff,0x03, 0x48,0x8b,0xcf, 0xff,0x15,X,X,X,X,
    0x4c,0x8b,0x4e,0x58, 0x4c,0x8d,0x45,0xff, 0x48,0x8b,0x4e,0x60, 0x48,0xb8,0xab,0xaa,0xaa,0xaa,0xaa,0xaa,0xaa,0x2a, 0x49,0x2b,0xc9, 0x48,0xf7,0xe9 };                                            /* 0x2378f5, in CCryPak::FReadRawAll */
static const short SIG_ENTRY[]  = { 0x4b,0x8d,0x04,0x40, 0x49,0x8b,0xd4, 0x49,0x8d,0x0c,0xc1, 0x4d,0x8b,0xc7, 0x4d,0x8b,0xce, 0xe8 };                                                                /* 0x2370c7: open files are 24 bytes each */
static const short SIG_GETDATA[] = { 0x48,0x89,0x5c,0x24,0x08, 0x48,0x89,0x6c,0x24,0x10, 0x44,0x88,0x4c,0x24,0x20, 0x56, 0x57, 0x41,0x56, 0x48,0x83,0xec,0x40, 0x48,0x8b,0x41,0x10, 0x41,0x8a,0xe8, 0x48,0x8b,0xf9, 0x48,0x85,0xc0, 0x74,0x13 };   /* 0x237670: CCachedFileData::GetData, data at +10h */
static const short SIG_METHOD[] = { 0x4c,0x8b,0x41,0x28, 0x49,0x8b,0xf9, 0x4c,0x8b,0xf2, 0x48,0x8b,0xe9, 0x4d,0x85,0xc0, 0x0f,0x84,X,X,X,X, 0x45,0x8b,0x48,0x08, 0x48,0x8d,0x04,0x3e, 0x49,0x3b,0xc1, 0x0f,0x8f,X,X,X,X, 0x48,0x85,0xff,
    0x0f,0x88,X,X,X,X, 0x0f,0x84,X,X,X,X, 0x41,0x0f,0xb7,0x48,0x18, 0x66,0x85,0xc9 };                                                                                                                 /* 0x23725e: file entry at +28h; in it the size at +8 and the packing method at +18h */
#undef X
typedef SIZE_T (*PFN_FRead)(BYTE *pak, void *to, SIZE_T len, SIZE_T n, SIZE_T file); typedef SIZE_T (*PFN_FReadAll)(BYTE *pak, void *to, SIZE_T len, SIZE_T file);
typedef void *(*PFN_GetData)(BYTE *d, BYTE refresh, BYTE unpack, BYTE locked, BYTE decrypt); typedef void (*PFN_Ref)(BYTE *d);
static PFN_FRead g_fread_orig; static PFN_FReadAll g_freadall_orig; static PFN_GetData g_getdata; static volatile LONG g_files_on, g_files_n; static int g_files_ok;
#define FILES_MIN 0x10000                               /* smaller files are unpacked in well under a millisecond: left to the game */
#ifdef FILESTAT   /* measuring build: which big files are unpacked how often (also counted while the part is off) */
static struct { DWORD size; LONG n; double ms; } g_fs[64]; static int g_nfs;
static void filestat(DWORD size, double ms) { int i; EnterCriticalSection(&g_cs); for (i = 0; i < g_nfs && g_fs[i].size != size; i++) ; if (i < 64) { if (i == g_nfs) g_nfs++; g_fs[i].size = size; g_fs[i].n++; g_fs[i].ms += ms; } LeaveCriticalSection(&g_cs); }
static void filestat_log(void) { int i; DWORD k = 0; ULONGLONG mb = 0, n = 0; double ms = 0; for (i = 0; i < g_nfs; i++) { n += g_fs[i].n; mb += (ULONGLONG)g_fs[i].size * g_fs[i].n >> 10; ms += g_fs[i].ms; }
    LOG(log_s("filestat: big files "); log_u(n); log_s(" times, MB "); log_u(mb >> 10); log_s(", ms "); log_u((ULONGLONG)ms); log_s(" |"); for (i = 0; i < g_nfs; i++) if (g_fs[i].n > 3 && k++ < 24) { log_s(" "); log_u(g_fs[i].size >> 20); log_s("MBx"); log_u(g_fs[i].n); }); g_nfs = 0; memset(g_fs, 0, sizeof g_fs); }
#endif
#ifdef FILECHECK
#define CHECK_ALL 1                                     /* test build: also serve reads of objects that filecheck has made the game unpack */
#else
#define CHECK_ALL 0
#endif
static void release(BYTE *d) { (*(PFN_Ref **)(void *)d)[2](d); }
/* The sound banks of the HD Sound Pack (43 and 71 MB) are packed, and the game makes a new object for every time a file is opened, so nothing is shared: in a ride through a town (under 5 minutes of the
 * game's time) it unpacked the same two files 88 times. Here the first object with such a big file is kept until nothing has read the file for a minute, and reads through later objects are served from it.
 * Only files of an archive named ...sound...: a kept object keeps its archive from being closed (the game would wait 2 seconds for it at 0xe0fde8), and level archives do get closed.
 * Kept objects are given back only inside the game's own read calls, never by the worker thread: the game deletes all objects when it shuts down, whatever their references. */
#define KEEP_MIN 0x1000000                              /* 16 MB */
#define KEEP_MAX 0xa000000                              /* all kept files together: 160 MB (the 288 MB of cutscene music are never kept) */
#define KEEP_MS  60000
#define TRIM_MS 5000.0                                  /* how often to look for kept files that are too old */
#define PTR(p, o) (*(BYTE **)(void *)((p) + (o)))
static struct { BYTE *d; DWORD size; double t; } g_keep[4]; static CRITICAL_SECTION g_kcs; static volatile LONG g_files_served, g_nkept; static int g_name_ok;
static const short SIG_NAME[] = { 0x48,0x8b,0x4b,0x30, 0x48,0x8d,0x91,0xa8,0x0a,0x00,0x00, 0x48,0x03,0x51,0x70, 0x48,0x8b,0xcd, 0xff,0x15 };   /* CCryPak::ClosePack compares the archive's name: archive + aa8h + [archive + 70h] */
static int is_sound(BYTE *d)                            /* the file's archive has "sound" in its name (Sounds_HD.pak) */
{
    static const BYTE W[] = "sound"; BYTE *c = PTR(d, 0x18), *f, *e; int i;
    if (!c || !g_name_ok) return 0;
    f = e = c + 0xaa8 + *(SIZE_T *)(void *)(c + 0x70); for (i = 0; i < 1024 && *e; i++, e++) if (*e == '\\' || *e == '/') f = e + 1;
    for (; f < e; f++) { for (i = 0; i < 5 && (f[i] | 0x20) == W[i]; i++) ; if (i == 5) return 1; }
    return 0;
}
static BYTE *keep_find(BYTE *d)                         /* the kept object with the same file (archive and directory entry) as d, with a reference added */
{
    BYTE *k = NULL; int i; EnterCriticalSection(&g_kcs);
    for (i = 0; i < 4; i++) if (g_keep[i].d && PTR(g_keep[i].d, 0x28) == PTR(d, 0x28) && PTR(g_keep[i].d, 0x18) == PTR(d, 0x18)) { k = g_keep[i].d; g_keep[i].t = now(); (*(PFN_Ref **)(void *)k)[1](k); break; }
    LeaveCriticalSection(&g_kcs); return k;
}
static double g_trim_t;                                 /* time of the last keep_trim */
static void keep_trim(BYTE *d, DWORD size)              /* d: takes over a reference to it; NULL: only drops what is too old (or everything, when the part is off) */
{
    BYTE *old[5]; int i, k, n = 0, at = -1; double t = now(); SIZE_T sum;
    EnterCriticalSection(&g_kcs);
    for (i = 0; i < 4; i++) {
        if (!g_keep[i].d) continue;
        if (d && PTR(g_keep[i].d, 0x28) == PTR(d, 0x28) && PTR(g_keep[i].d, 0x18) == PTR(d, 0x18)) { g_keep[i].t = t; old[n++] = d; d = NULL; }      /* another thread was faster */
        else if (!g_files_on || t - g_keep[i].t > KEEP_MS) { old[n++] = g_keep[i].d; g_keep[i].d = NULL; }
    }
    if (d) {
        for (;;) {                                      /* room for it: the ones not read for longest go first */
            for (sum = size, k = -1, at = -1, i = 0; i < 4; i++) { if (!g_keep[i].d) { at = i; continue; } sum += g_keep[i].size; if (k < 0 || g_keep[i].t < g_keep[k].t) k = i; }
            if (k < 0 || (at >= 0 && sum <= KEEP_MAX)) break;
            old[n++] = g_keep[k].d; g_keep[k].d = NULL;
        }
        g_keep[at].d = d; g_keep[at].size = size; g_keep[at].t = t;
    }
    for (i = k = 0; i < 4; i++) { if (g_keep[i].d) k++; }
    g_nkept = k; g_trim_t = t;
    LeaveCriticalSection(&g_kcs);
    while (n) release(old[--n]);
}
#ifdef _MSC_VER
static void copy(BYTE *to, const BYTE *from, SIZE_T n) { __movsb(to, from, n); }
#else
static void copy(BYTE *to, const BYTE *from, SIZE_T n) { __asm__ volatile("rep movsb" : "+D"(to), "+S"(from), "+c"(n) : : "memory"); }
#endif
static SIZE_T readable(DWORD pos, DWORD size, SIZE_T len, SIZE_T n, int all)   /* bytes such a read returns: the same rules as the game's functions (0x237180, 0x237874) */
{
    SIZE_T want = len * n;
    if (all) return len == size ? size : 0;
    if (pos >= size) return 0;
    if (want > size - pos) { want = size - pos; want = want < len ? 0 : want - want % len; }
    return want;
}
/* before a read. 1 = the read is done (from a kept file), *ret = what the game's function would have returned. all: FReadRawAll, len = the size of the file */
static int file_ready(BYTE *pak, BYTE *to, SIZE_T len, SIZE_T n, SIZE_T file, int all, SIZE_T *ret)
{
    CRITICAL_SECTION *cs = (CRITICAL_SECTION *)(void *)(pak + 0x20); BYTE *a, *e, *d = NULL, *fe, *k = NULL; DWORD size = 0, pos = 0, *at; SIZE_T want = 0; int big = 0, text = 0, gone = 0;
    EnterCriticalSection(cs);                           /* a writer keeps this for its whole time, so the table stands still now */
    a = PTR(pak, 0x58); e = PTR(pak, 0x60);
    if (a && file - 1 < (SIZE_T)(e - a) / 24) {
        a += (file - 1) * 24; at = (DWORD *)(void *)a; d = PTR(a, 8); fe = d ? PTR(d, 0x28) : NULL;                       /* +0 position, +8 object, +10h flags: 4000h = text mode */
        if (fe && *(WORD *)(void *)(fe + 0x18) == 8 && (size = *(DWORD *)(void *)(fe + 8)) >= FILES_MIN && (CHECK_ALL || !PTR(d, 0x10))) {     /* 8 = zip's usual packing; not unpacked yet */
            pos = at[0]; text = (at[4] & 0x4000) != 0;
            big = size >= KEEP_MIN && size <= KEEP_MAX && is_sound(d);
            if (big && !text && (k = keep_find(d)) != NULL) {
                if (all) pos = 0;
                want = readable(pos, size, len, n, all); if (want) at[0] = pos + (DWORD)want;
            } else (*(PFN_Ref **)(void *)d)[1](d);      /* AddRef */
        } else d = NULL;
    }
    LeaveCriticalSection(cs);
    if (k) { copy(to, PTR(k, 0x10) + pos, want); release(k); InterlockedIncrement(&g_files_served); *ret = all ? want : want / len; return 1; }
    if (!d) return 0;
    {
#ifdef FILESTAT
        double t = now(); void *p = g_files_on ? g_getdata(d, 0, 1, 0, 0) : NULL; if (size >= 0x400000) filestat(size, now() - t);
#else
        void *p = g_getdata(d, 0, 1, 0, 0);
#endif
        InterlockedIncrement(&g_files_n);
        if (p && !text) {                               /* the game's own read keeps the file open until it is done. Closed by another thread while it was unpacked here? Then the number may already belong to another file */
            EnterCriticalSection(cs); a = PTR(pak, 0x58); e = PTR(pak, 0x60);
            gone = !a || file - 1 >= (SIZE_T)(e - a) / 24 || PTR(a + (file - 1) * 24, 8) != d;
            LeaveCriticalSection(cs);
            if (gone) { if (all) pos = 0; want = readable(pos, size, len, n, all); copy(to, (BYTE *)p + pos, want); *ret = all ? want : want / len; }
        }
        if (p && big) keep_trim(d, size); else { release(d); if (g_nkept) keep_trim(NULL, 0); }
    }
    return gone;
}
#ifdef FILESTAT
#define g_files_on 1
#endif
#ifdef FILECHECK   /* test build: every served read is done again by the game's own function; content, return value and position must be the same */
static volatile LONG g_chk_same, g_chk_diff;
static DWORD filepos(BYTE *pak, SIZE_T file, const DWORD *set) { CRITICAL_SECTION *cs = (CRITICAL_SECTION *)(void *)(pak + 0x20); BYTE *a, *e; DWORD r = 0; EnterCriticalSection(cs); a = PTR(pak, 0x58); e = PTR(pak, 0x60); if (a && file - 1 < (SIZE_T)(e - a) / 24) { DWORD *at = (DWORD *)(void *)(a + (file - 1) * 24); r = at[0]; if (set) at[0] = *set; } LeaveCriticalSection(cs); return r; }
static void filecheck(BYTE *pak, BYTE *to, SIZE_T len, SIZE_T n, SIZE_T file, SIZE_T r, DWORD p0) { DWORD p1 = filepos(pak, file, &p0), p2; SIZE_T r2, i, k = r * len; BYTE *t = len > KEEP_MAX || n > KEEP_MAX || len * n > KEEP_MAX ? NULL : HeapAlloc(GetProcessHeap(), 0, len * n + 1);
    if (!t) { filepos(pak, file, &p1); return; } r2 = g_fread_orig(pak, t, len, n, file); p2 = filepos(pak, file, NULL);
    for (i = 0; i < k && t[i] == to[i]; i++) ;
    if (r2 == r && p1 == p2 && i == k) InterlockedIncrement(&g_chk_same); else if (InterlockedIncrement(&g_chk_diff) < 20) LOG(log_s("filecheck: DIFFERENT, returned "); log_u(r); log_s(" game "); log_u(r2); log_s(", position "); log_u(p1); log_s(" game "); log_u(p2); log_s(", same bytes "); log_u(i); log_s(" of "); log_u(k)); HeapFree(GetProcessHeap(), 0, t); }
static SIZE_T my_fread(BYTE *pak, void *to, SIZE_T len, SIZE_T n, SIZE_T file) { SIZE_T r; DWORD p0 = filepos(pak, file, NULL); if (g_files_on && len && n && file_ready(pak, to, len, n, file, 0, &r)) { filecheck(pak, to, len, n, file, r, p0); return r; } return g_fread_orig(pak, to, len, n, file); }
#else
static SIZE_T my_fread(BYTE *pak, void *to, SIZE_T len, SIZE_T n, SIZE_T file) { SIZE_T r; if (g_nkept && (!g_files_on || now() - g_trim_t > TRIM_MS)) keep_trim(NULL, 0); if (g_files_on && len && n && file_ready(pak, to, len, n, file, 0, &r)) return r; return g_fread_orig(pak, to, len, n, file); }
#endif
static SIZE_T my_freadall(BYTE *pak, void *to, SIZE_T len, SIZE_T file) { SIZE_T r; if (g_files_on && len && file_ready(pak, to, len, 1, file, 1, &r)) return r; return g_freadall_orig(pak, to, len, file); }
#undef g_files_on
static void files_set(int on)
{
    static int looked; static const BYTE HEAD[7] = { 0x48,0x8b,0xc4, 0x48,0x89,0x58,0x08 };
    if (!looked && on) {
        BYTE *a, *b, *c, *d, *m, **sa; int i; looked = 1;
        a = g_text ? scan1(SIG_FREAD, NSIG(SIG_FREAD), "file read") : NULL; c = g_text ? scan1(SIG_ENTRY, NSIG(SIG_ENTRY), "open file entry") : NULL;
        d = g_text ? scan1(SIG_GETDATA, NSIG(SIG_GETDATA), "unpack") : NULL; m = g_text ? scan1(SIG_METHOD, NSIG(SIG_METHOD), "packing method") : NULL; g_name_ok = g_text && scan1(SIG_NAME, NSIG(SIG_NAME), "archive name") != NULL;   /* not found: unpacking outside the lock works, nothing is kept */
        if (a && c && d && m && c > a && c < a + 0x80 && same(a - 0x3a, HEAD, 7) && (sa = slot_find(g_base, a - 0x3a)) != NULL) {
            a -= 0x3a; b = sa[1];                       /* FReadRawAll is the next function of the class; its code must fit too */
            if (b > g_text && b + 0x100 < g_text + g_text_len && same(b, HEAD, 7)) { for (i = 0; i < NSIG(SIG_FREADALL) && (SIG_FREADALL[i] < 0 || b[0x35 + i] == (BYTE)SIG_FREADALL[i]); i++) ; } else i = 0;
            if (i == NSIG(SIG_FREADALL)) { g_getdata = (PFN_GetData)(void *)d; g_fread_orig = (PFN_FRead)(void *)a; g_freadall_orig = (PFN_FReadAll)(void *)b; g_files_ok = slot_set(sa, (void *)my_fread) && slot_set(sa + 1, (void *)my_freadall); }
        }
    }
    g_files_on = on && g_files_ok; feature_log("no file waits", g_files_on, on && !g_files_ok ? "code not found, like the game" : NULL);
}
