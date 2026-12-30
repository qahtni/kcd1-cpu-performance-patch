/* OwnCores */
/* -- cores: with two threads per core, a job worker or driver thread on the other half of the main thread's core costs it about a third of its speed. The two busiest
 *    threads get the 3rd and 4th core for themselves, everything else in the game shares the rest. New threads are picked up once a second, later every 5 s. -- */
#ifndef MIN_CORES
#define MIN_CORES 6
#endif
static BYTE **g_rend_pp; static int g_rt_off, g_tid_off; static int g_cores_want, g_cores_state, g_cores_max;   /* state: 0 = as the game starts, 1 = set, -1 = not possible */
static ULONG_PTR g_core[64], g_core_all, g_core_cut; static int g_ncore; static struct { DWORD id; ULONG_PTR m, last, was; DWORD gen; } g_thr[1024];   /* m: cores wanted and set (0 = set again), last: set by us, was: what the thread had before */ static int g_nthr; static DWORD g_gen;
#define X (-1)
static const short SIG_RT[]     = { 0xff,0x15,X,X,X,X, 0x48,0x8b,0x0d,X,X,X,X, 0x48,0x8b,0x91,X,X,0x00,0x00, 0x89,0x42,X, 0x8b,0xd0, 0x48,0x8b,0x0d,X,X,X,X, 0x4c,0x8b,0x01, 0x41,0xff,0x90 };   /* 0x1fd0888: render thread start, renderer->pRT->threadId = GetCurrentThreadId() */
#undef X
static int cores_find(void)
{
    static BYTE buf[16384]; DWORD n = sizeof buf, i; ULONG_PTR pm = 0, sm = 0; BYTE best = 0; int total = 0; BYTE *a;
    if (!GetProcessAffinityMask(GetCurrentProcess(), &pm, &sm) || !pm || GetActiveProcessorGroupCount() != 1) { LOG(log_s("own cores: off, more than 64 threads in this CPU")); return 0; }
    for (i = 0; i < 20 && pm != sm; i++) { Sleep(100); if (!GetProcessAffinityMask(GetCurrentProcess(), &pm, &sm)) break; }     /* while it starts, the game itself sits on one core after the other for a moment (0xe110cc) */
    if (pm != sm) { LOG(log_s("own cores: off, another program has already chosen the cores for the game")); return 0; }
    if (!GetLogicalProcessorInformationEx(RelationProcessorCore, (void *)buf, &n)) { LOG(log_s("own cores: off, CPU layout not readable")); return 0; }
    for (i = 0; i < n; i += ((SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX *)(void *)(buf + i))->Size) { PROCESSOR_RELATIONSHIP *c = &((SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX *)(void *)(buf + i))->Processor; if (((BYTE *)c)[1] > best) best = ((BYTE *)c)[1]; }
    g_core_all = 0;
    for (i = 0, g_ncore = 0; i < n; i += ((SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX *)(void *)(buf + i))->Size) {
        PROCESSOR_RELATIONSHIP *c = &((SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX *)(void *)(buf + i))->Processor; ULONG_PTR m = c->GroupMask[0].Mask;
        if (g_cores_max && total >= g_cores_max) break;
        total++; g_core_all |= m; if (((BYTE *)c)[1] == best && (m & (m - 1)) && g_ncore < 64) g_core[g_ncore++] = m;   /* fast core with two threads */
    }
    g_core_cut = g_core_all;
    if (g_ncore < MIN_CORES) { LOG(log_s("own cores: off, needs 6 or more fast cores with two threads each, found "); log_u((ULONGLONG)g_ncore); log_s(" of "); log_u((ULONGLONG)total)); return 0; }
    a = scan1(SIG_RT, NSIG(SIG_RT), "render thread start"); if (!a) return 0;
    g_rend_pp = (BYTE **)(void *)rel32(a + 9); memcpy(&g_rt_off, a + 16, 4); g_tid_off = a[22];
    LOG(log_s("own cores: "); log_u((ULONGLONG)total); log_s(" cores, main thread on "); log_x(g_core[2]); log_s(", render thread on "); log_x(g_core[3])); return 1;
}
static DWORD render_tid(void)                       /* checked reads: at game exit the objects may be gone already */
{
    BYTE *r = g_rend_pp ? *g_rend_pp : NULL, *t = r && !IsBadReadPtr(r + g_rt_off, 8) ? *(BYTE **)(r + g_rt_off) : NULL;
    return t && !IsBadReadPtr(t + g_tid_off, 4) ? *(DWORD *)(t + g_tid_off) : 0;
}
static void cores_pass(int on)                      /* 1: set, 0: give every thread back what it had, -1: g_core_all for all (testing) */
{
    THREADENTRY32 e; HANDLE s, h; DWORD me = GetCurrentProcessId(), mt = g_tid_main, rt = mt ? render_tid() : 0; int i, j, set = 0, bad = 0, seen = 0; ULONG_PTR mm, rm, om;
    if (on > 0 && (!rt || !mt || rt == mt)) return;                                  /* not in the 3D menu yet */
    mm = on > 0 ? g_core[2] : g_core_all; rm = on > 0 ? g_core[3] : g_core_all; om = on > 0 ? g_core_all & ~(mm | rm) : g_core_all;
    s = CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0); if (s == INVALID_HANDLE_VALUE) return;
    g_gen++; e.dwSize = sizeof e;
    if (Thread32First(s, &e)) do {
        ULONG_PTR w, had; if (e.th32OwnerProcessID != me) continue;
        seen++; w = e.th32ThreadID == mt ? mm : e.th32ThreadID == rt ? rm : om;
        for (i = 0; i < g_nthr && g_thr[i].id != e.th32ThreadID; i++) ;
        if (i == g_nthr) { if (g_nthr == 1024) continue; g_thr[i].id = e.th32ThreadID; g_thr[i].m = g_thr[i].last = g_thr[i].was = 0; g_nthr++; }
        g_thr[i].gen = g_gen; if (!on) { if (!g_thr[i].was) continue; w = g_thr[i].was; } else if (g_thr[i].m == w) continue;
        if ((h = OpenThread(THREAD_SET_INFORMATION | THREAD_QUERY_INFORMATION, FALSE, e.th32ThreadID)) != NULL) {
            if ((had = SetThreadAffinityMask(h, w)) != 0) { set++; if (!on) w = 0; else if (had != g_thr[i].last) g_thr[i].was = had; g_thr[i].m = g_thr[i].last = w; if (!on) g_thr[i].was = 0; } else bad++;
            CloseHandle(h); } else bad++;
    } while (Thread32Next(s, &e));
    CloseHandle(s);
    for (i = j = 0; i < g_nthr; i++) if (g_thr[i].gen == g_gen) { if (i != j) { g_thr[j].id = g_thr[i].id; g_thr[j].m = g_thr[i].m; g_thr[j].last = g_thr[i].last; g_thr[j].was = g_thr[i].was; g_thr[j].gen = g_thr[i].gen; } j++; }   /* forget threads that ended: their ids come back */
    g_nthr = j;
    if (g_cores_state != (on > 0)) { g_cores_state = on > 0; LOG(log_s("own cores: "); log_s(on > 0 ? "on, " : "off, "); log_u((ULONGLONG)seen); log_s(" threads, set "); log_u((ULONGLONG)set); log_s(", failed "); log_u((ULONGLONG)bad); log_s(" (main "); log_u(mt); log_s(", render "); log_u(rt); log_s(")")); }
}
static void cores_set(int on)
{
    if (!g_ncore && on && g_cores_state != -1 && !cores_find()) g_cores_state = -1;
    if (g_cores_state == -1) { g_cores_want = 0; return; }
    if (!on && g_cores_state == 1) cores_pass(g_cores_max ? -1 : 0);
    g_cores_want = on; if (!on) LOG(log_s("own cores: off"));
}
static void cores_tick(void) { static DWORD n; int i; if (!g_cores_want) return; n++; if (n % 125 == 0) for (i = 0; i < g_nthr; i++) g_thr[i].m = 0; /* every 25 s set all again: a new thread can have the id of one that has ended */ if (g_cores_state != 1 || n % (n < 600 ? 5 : 25) == 0) cores_pass(1); }   /* called every 0.2 s */
static void cores_limit(int n)   /* testing on a bigger CPU */
{
    int want = g_cores_want; if (g_cores_state == 1) cores_pass(0);
    g_cores_max = n; g_ncore = 0; g_nthr = 0; g_cores_state = 0; g_cores_want = 0; cores_find(); if (g_core_all && n) { g_cores_state = 1; cores_pass(-1); } LOG(log_s("cores: the game uses "); log_x(g_core_all)); if (want && g_ncore >= MIN_CORES) g_cores_want = 1;
}
