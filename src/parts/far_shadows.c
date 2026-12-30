/* FarShadows, FarShadowFrames: the far sun shadow cascades are redrawn less often.
 * This part also finds the 3D engine's settings (g_cv_pp), which texture_checks.c needs. */
#define FR_SKIP    0xa3             /* ShadowMapFrustum: byte, 1 = this frame reuses the old shadow map (sparse update) */
#define FR_LOD     0x1074           /* ShadowMapFrustum::nShadowMapLod */
#define FR_TYPE    0x0              /* ShadowMapFrustum::m_eFrustumType (int): 0 = dynamic cascade, 1 = "dynamic distance" = this
                                     * lod's static casters come from the engine shadow cache (r_ShadowsCache); written every frame
                                     * at WHGame.dll+0x381d6f before the hooked call */
#define X (-1)
/* in CLightEntity::FillFrustumCastersList_SUN (Steam 1.9.8: 0x37fd48) */
static const short SIG_GATE[]  = { 0x41,0x8b,0x47,0x10, 0x4c,0x8d,0x05,X,X,X,X, 0x41,0x03,0x44,0xe8,0x04, 0x33,0xd2, 0x41,0xf7,0x34,0xe8 };   /* (frame + tab[lod].off) % tab[lod].period */
static const short SIG_CVAR[]  = { 0x41,0x39,0xbe,X,X,0x00,0x00, 0x0f,0x84,X,X,X,X, 0x48,0x8b,0x0d,X,X,X,X, 0x48,0x8b,0x01, 0xff,0x90,X,X,0x00,0x00, 0x41,0x3b,0xc5 };   /* cmp [cvars + e_ShadowsSparseGSMUpdate], 0 */
static const short SIG_RESET[] = { 0x41,0x8a,0xd5, 0xe8,X,X,X,X, 0x48,0x8b,0x0e, 0x40,0x38,0xb9,0xa3,0x00,0x00,0x00 };   /* call ShadowMapFrustum::ResetCasterLists; cmp [fr+0xa3], 0 */
static const short SIG_JE[]    = { 0x48,0x8b,0x88,X,X,0x00,0x00, 0x48,0x85,0xc9, 0x0f,0x84,X,X,X,X, 0x39,0x79,0x08, 0x0f,0x84,X,X,X,X, 0x41,0x8a,0xcd, 0xe9 };   /* "caster list empty: no skip allowed" */
/* in CLightEntity::ProcessFrustum (0x381f78): call InitShadowFrustum_SUN_Conserv(this, pFr**, types, boxSize, dist, lod, passInfo) */
static const short SIG_INIT[]  = { 0xf3,0x0f,0x11,0x5c,0x24,0x20, 0x0f,0x28,0xde, 0xe8,X,X,X,X, 0x48,0x8b,0x07, 0x83,0xc9,0xff };
#undef X
static int *g_tab;            /* {int period, int offset} x16 */
static BYTE **g_cv_pp; static int g_cv_off;   /* 3D engine CVars*, offset of e_ShadowsSparseGSMUpdate */
static BYTE *g_reset_site, *g_je_site, *g_init_site; static int FR_CASTERS = 0x1a8;   /* ShadowMapFrustum: PodArray<IShadowCaster*>* (count at +8) */
static BYTE **g_rend; static int g_gpus_off;           /* renderer, and the place in its function table of "how many graphics cards draw in turns" */
static int one_gpu(void) { BYTE *r = *g_rend; return r && (*(int (***)(BYTE *))(void *)r)[g_gpus_off / 8](r) == 1; }
static int sites_find(void)
{
    BYTE *gate, *cv, *rs, *je, *in, *q;
    if (!text_find(g_base)) return 0;
    gate = scan1(SIG_GATE, NSIG(SIG_GATE), "period table"); cv = scan1(SIG_CVAR, NSIG(SIG_CVAR), "sparse update cvar");
    rs = scan1(SIG_RESET, NSIG(SIG_RESET), "caster list reset"); je = scan1(SIG_JE, NSIG(SIG_JE), "skip test"); in = scan1(SIG_INIT, NSIG(SIG_INIT), "cascade init call");
    if (!gate || !cv || !rs || !je || !in) return 0;
    for (q = cv - 3; q > cv - 96 && !(q[0] == 0x4c && q[1] == 0x8b && q[2] == 0x35); q--) ;   /* mov r14, [rip + CVars*] */
    if (q <= cv - 96) { LOG(log_s("signature 'cvars pointer': not found")); return 0; }
    g_tab = (int *)(void *)rel32(gate + 7); g_cv_pp = (BYTE **)(void *)rel32(q + 3); memcpy(&g_cv_off, cv + 3, 4); g_rend = (BYTE **)(void *)rel32(cv + 16); memcpy(&g_gpus_off, cv + 25, 4);
    g_reset_site = rs + 3; g_je_site = je + 19; memcpy(&FR_CASTERS, je + 3, 4); g_init_site = in + 9;
    LOG(log_s("sites: table +"); log_x((ULONG_PTR)((BYTE *)g_tab - g_base)); log_s(" cvars +"); log_x((ULONG_PTR)((BYTE *)g_cv_pp - g_base)); log_s(" [+"); log_x((ULONG_PTR)g_cv_off);
        log_s("] reset call +"); log_x((ULONG_PTR)(g_reset_site - g_base)); log_s(" skip test +"); log_x((ULONG_PTR)(g_je_site - g_base)); log_s(" init call +"); log_x((ULONG_PTR)(g_init_site - g_base));
        log_s(" casters +"); log_x((ULONG_PTR)FR_CASTERS));
    return 1;
}

/* ---- stagger: periods of the far sun cascades ---- */
static const int TAB_STOCK[10] = { 1, 0, 1, 0, 2, 1, 2, 0, 2, 0 };
static int g_tab_ok;
static int g_period[16] = { 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 };
static const int g_phase[16] = { 0, 0, 1, 0, 2, 3, 5, 7, 0, 0, 0, 0, 0, 0, 0, 0 };   /* periods 2/4/8: never two cascades in one frame */
static int g_keeplist; static ULONGLONG g_kept;
static int g_smart; static float g_move = 0.05f, g_mindot = 0.985f;
static int three(const char *v, int *p)          /* "2,8,16" (or with blanks between them); whatever follows the third number is a comment. 0 = not three numbers */
{
    int i;
    for (i = 0; i < 3; i++) {
        while (*v == ' ' || *v == '\t' || (i && *v == ',')) v++;
        if (*v < '0' || *v > '9') return 0;
        for (p[i] = 0; *v >= '0' && *v <= '9'; v++) if (p[i] < 1000) p[i] = p[i] * 10 + (*v - '0');
    }
    return 1;
}
static void stagger_set(const char *v)
{
    int p[3], i, *tab;
    if (!three(v, p)) { LOG(log_s("far shadow frames: three numbers are needed, like 2,8,16; not changed")); return; }
    if (!g_tab_ok) { LOG(log_s("stagger: table not recognised, nothing changed")); return; }
    tab = g_tab;
    for (i = 0; i < 3; i++) {
        if (p[i] < 1) p[i] = 1;
        if (p[i] > 64) p[i] = 64;
        g_period[2 + i] = p[i];
        if (!g_smart) { tab[(2 + i) * 2 + 1] = g_phase[2 + i] % p[i]; tab[(2 + i) * 2] = p[i]; }   /* offset first */
    }
    LOG(log_s("stagger: cascade 2/3/4 update every "); log_u(p[0]); log_s("/"); log_u(p[1]); log_s("/"); log_u(p[2]); log_s(" frames"));
}

/* ---- why stock periods above 2 do nothing ----
 * On a skipped frame the game empties the cascade's caster list (that is what skips the drawing; the old shadow map is
 * reused), and an empty list forbids the next skip. So a cascade is redrawn every 2nd frame whatever its period says.
 * Keeping the list instead (0.2.1) makes the skipped frames draw: slower than stock, so g_keeplist stays 0.
 * 0.2.2: in smart mode the "list empty: no skip" jump is removed; the plugin itself knows whether a cascade has been drawn. */
typedef void (*PFN_Reset)(void *fr, BYTE flag);
static PFN_Reset g_reset_orig;
static void my_reset(void *fr, BYTE flag)
{
    if (g_keeplist && *((BYTE *)fr + FR_SKIP)) { g_kept++; return; }
    g_reset_orig(fr, flag);
}

/* ---- smart stagger: replaces the call to InitShadowFrustum_SUN_Conserv ---- */
typedef void (*PFN_Init)(void *self, void **ppFr, int types, float box, float dist, int lod, void *pass);
static PFN_Init g_init_orig;
static struct { void *fr; unsigned frame; float pos[3], dir[3]; } g_st[16];
static struct { ULONGLONG upd[16], skip[16], early[16], cast[16], castn[16], defer[16], cached[16]; } g_sc;
/* fill statistics of the cached frustums (measuring tool): frames in which the shadow cache handed new casters to a cached
 * cascade, their sum, and the runs of consecutive such frames (one run = one rebuild being filled) */
static struct { ULONGLONG frames, casters, runs, maxrun, cur; } g_cf[16];
static unsigned g_cf_frame = 0xffffffffu; static int g_cf_cnt, g_ncached; static BYTE *g_cf_base; static int g_cf_ok;
static int g_spread = 1; static unsigned g_far_frame = 0xffffffffu;   /* spread: at most one of the cascades 3+ is redrawn per frame */
static volatile LONG g_fmask;   /* bit n: cascade n's caster list was filled when this frame started = it was redrawn in the frame before */
static void my_init(void *self, void **ppFr, int types, float box, float dist, int lod, void *pass)
{
    g_tid_main = GetCurrentThreadId();
    if (lod >= 0 && lod < 16 && ppFr && *ppFr) {   /* casters gathered at this cascade's last redraw (the list is emptied on skipped frames) */
        void *l = *(void **)((BYTE *)*ppFr + FR_CASTERS); int n = l ? *(int *)((BYTE *)l + 8) : 0;
        if (n > 0) { g_sc.cast[lod] += (unsigned)n; g_sc.castn[lod]++; g_fmask |= 1 << lod; }
    }
    if (g_smart && g_tab_ok && lod >= 1 && lod < 16 && ppFr && *ppFr && pass) {
        BYTE *fr = (BYTE *)*ppFr, *cv = *g_cv_pp; const float *cam = *(const float **)((BYTE *)pass + 0x18);
        unsigned frame = *(unsigned *)((BYTE *)pass + 0x10), age = frame - g_st[lod].frame; int *tab = g_tab + lod * 2;
        int per = g_period[lod], valid, due, moved = 0;
        void *list = *(void **)(fr + FR_CASTERS);
        /* 0.3.8: a lod the shadow cache handles is never skipped. On a skipped frame (fr+0xa3) the renderer does not merge
         * the cached map into this cascade and reuses an old depth texture: far building shadows went missing. */
        if (frame != g_cf_frame) { g_cf_frame = frame; g_ncached = g_cf_cnt; g_cf_cnt = 0; g_cf_ok = 0; g_cf_base = (BYTE *)ppFr - lod * 0x10; }
        else if (g_cf_base == (BYTE *)ppFr - lod * 0x10) g_cf_ok = 1;   /* the frustum pointers really are slots of one array (0x10 apart) */
        if (*(int *)(fr + FR_TYPE) != 0) {
            tab[0] = 1; tab[1] = 0; g_st[lod].fr = 0; g_sc.cached[lod]++; g_cf_cnt++;
            if (g_cf_ok && g_ncached > 0 && g_ncached < 8) {   /* the paired cached frustum sits g_ncached slots further on */
                BYTE **slot = (BYTE **)((BYTE *)ppFr + g_ncached * 0x10), *cf;
                if (!IsBadReadPtr(slot, 8) && (cf = *slot) != NULL && !IsBadReadPtr(cf, 0x1080) && *(int *)cf == 2 && *(int *)(cf + FR_LOD) == lod) {
                    void *cl = *(void **)(cf + FR_CASTERS); int cn = (cl && !IsBadReadPtr(cl, 16)) ? *(int *)((BYTE *)cl + 8) : 0;
                    if (cn > 0) { g_cf[lod].frames++; g_cf[lod].casters += (unsigned)cn; if (!g_cf[lod].cur++) g_cf[lod].runs++; if (g_cf[lod].cur > g_cf[lod].maxrun) g_cf[lod].maxrun = g_cf[lod].cur; }
                    else g_cf[lod].cur = 0;
                }
            }
            g_init_orig(self, ppFr, types, box, dist, lod, pass); return;
        }
        float px = cam[3], py = cam[7], pz = cam[11], dx = cam[1], dy = cam[5], dz = cam[9];
        valid = cv && *(int *)(cv + g_cv_off) && one_gpu() && per > 1 && g_st[lod].fr == fr && list && *(int *)(fr + FR_LOD) == lod;
        due = age >= (unsigned)per || (frame + (unsigned)g_phase[lod]) % (unsigned)per == 0;
        if (valid && !due && age >= 2) {
            float mx = px - g_st[lod].pos[0], my = py - g_st[lod].pos[1], mz = pz - g_st[lod].pos[2], lim = g_move * box;
            moved = mx * mx + my * my + mz * mz > lim * lim || dx * g_st[lod].dir[0] + dy * g_st[lod].dir[1] + dz * g_st[lod].dir[2] < g_mindot;
        }
        if (valid && g_spread && lod >= 3 && (due || moved) && g_far_frame == frame && age < 2u * (unsigned)per + 4u) { due = 0; moved = 0; g_sc.defer[lod]++; }   /* another far cascade is redrawn in this frame: this one waits a frame */
        if (valid && !due && !moved) {   /* skip: old projection stays; make the game's own check skip the caster gather too */
            tab[1] = (frame & 1) ? 0 : 1; tab[0] = 2; g_sc.skip[lod]++;
            /* stock empties the caster lists on a skipped frame only when the frustum's update mask is set, and that is
             * set by the init call skipped here: without this the old list would be drawn again (0.2.2: slower than stock) */
            if (g_reset_orig) g_reset_orig(fr, 1);
            return;
        }
        tab[0] = 1; tab[1] = 0;
        g_st[lod].fr = fr; g_st[lod].frame = frame; g_st[lod].pos[0] = px; g_st[lod].pos[1] = py; g_st[lod].pos[2] = pz;
        g_st[lod].dir[0] = dx; g_st[lod].dir[1] = dy; g_st[lod].dir[2] = dz;
        g_sc.upd[lod]++; if (moved) g_sc.early[lod]++; if (lod >= 3 && per > 1) g_far_frame = frame;   /* one that is redrawn in every frame does not hold the other back */
    }
    g_init_orig(self, ppFr, types, box, dist, lod, pass);
}
static BYTE COUNT_JE[6]; static const BYTE COUNT_NOP[6] = { 0x66, 0x0f, 0x1f, 0x44, 0x00, 0x00 };   /* COUNT_JE = the stock bytes, saved at start */
static int count_patch(int on)
{
    BYTE *site = g_je_site; const BYTE *want = on ? COUNT_NOP : COUNT_JE;
    if (same(site, want, 6)) return 1;
    if (!same(site, on ? COUNT_JE : COUNT_NOP, 6)) { LOG(log_s("smart: skip test differs from the supported build, not changed")); return 0; }
    return code_set(site, want, 6);
}
static void smart_set(const char *v)
{
    int on = *v == '1', i, *tab = g_tab;
    if (!g_init_orig || !g_reset_orig || !g_tab_ok) { LOG(log_s("smart: hook not installed")); return; }
    g_smart = 0; Sleep(50);
    if (!count_patch(on)) on = 0;
    tab[3] = 0; tab[2] = 1;   /* cascade 1: stock */
    for (i = 2; i < 5; i++) { tab[i * 2 + 1] = g_phase[i] % g_period[i]; tab[i * 2] = g_period[i]; }   /* plain table mode values */
    memset(&g_sc, 0, sizeof g_sc); memset(g_st, 0, sizeof g_st);
    g_smart = on;
    LOG(log_s("smart: "); log_s(on ? "on" : "off"); log_s(", periods "); log_u(g_period[1]); log_s("/"); log_u(g_period[2]); log_s("/"); log_u(g_period[3]); log_s("/"); log_u(g_period[4]));
}
static void init_hook_install(void)
{
    BYTE *site = g_init_site, *fn, *stub;
    if (!site) return;
    fn = rel32(site + 1);
    if (site[0] != 0xE8) { LOG(log_s("cascade hook: code differs from the supported build, not installed")); return; }
    if (!stub_page()) { LOG(log_s("cascade hook: no memory near WHGame.dll, not installed")); return; }
    stub = g_stub_page + 64; jump_write(stub, (void *)my_init);
    g_init_orig = (PFN_Init)(void *)fn;
    if (!patch5(site, 0xe8, stub)) { g_init_orig = NULL; LOG(log_s("cascade hook: cannot write, not installed")); return; }
    LOG(log_s("cascade hook installed at WHGame.dll+"); log_x((ULONG_PTR)(site - g_base)));
}
static void reset_hook_install(void)
{
    BYTE *site = g_reset_site, *fn, *stub;
    if (!site) return;
    fn = rel32(site + 1);
    if (site[0] != 0xE8 || !g_stub_page) { LOG(log_s("caster list hook: code differs from the supported build, not installed")); return; }
    stub = g_stub_page + 96; jump_write(stub, (void *)my_reset);
    g_reset_orig = (PFN_Reset)(void *)fn;
    if (!patch5(site, 0xe8, stub)) { g_reset_orig = NULL; LOG(log_s("caster list hook: cannot write, not installed")); return; }
    LOG(log_s("caster list hook installed at WHGame.dll+"); log_x((ULONG_PTR)(site - g_base)));
}
/* called once, when WHGame.dll is there: finds the places and switches the built-in defaults on */
static void shadows_start(void)
{
    if (!sites_find()) { LOG(log_s("this build of the game is not supported: shadow patch off")); return; }
    g_tab_ok = same((const BYTE *)g_tab, (const BYTE *)TAB_STOCK, sizeof TAB_STOCK);
    LOG(log_s(g_tab_ok ? "cascade period table found (stock 1,1,2,2,2)" : "cascade period table has unexpected values: shadow patch off"));
    if (g_tab_ok) { memcpy(COUNT_JE, g_je_site, 6); init_hook_install(); reset_hook_install();
        if (g_init_orig && g_reset_orig) { stagger_set("2,8,16"); smart_set("1"); }   /* built-in defaults; KCDPerf.ini lines come after and win */
    }
}
/* the two settings */
static char g_far_frames[32] = "2,8,16"; static int g_far_on = 1;
static void far_apply(void) { if (g_far_on) { stagger_set(g_far_frames); smart_set("1"); } else { smart_set("0"); stagger_set("2,2,2"); } }
