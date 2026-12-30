/* The settings of KCDPerf.ini and the commands of KCDPerf.cmd: which line switches which part. */
static int starts(const char *s, const char *p) { while (*p) if (*s++ != *p++) return 0; return 1; }
static float parse_f(const char *v)
{
    float r = 0, sc = 1; int neg = 0;
    if (*v == '-') { neg = 1; v++; }
    for (; *v >= '0' && *v <= '9'; v++) r = r * 10 + (float)(*v - '0');
    if (*v == '.' || *v == ',') for (v++; *v >= '0' && *v <= '9'; v++) { sc *= 0.1f; r += sc * (float)(*v - '0'); }
    return neg ? -r : r;
}
static void settings_log(void)
{
    LOG(log_s("settings: FarShadows "); log_s(g_smart ? "on" : "off"); log_s(", FarShadowFrames "); log_u((ULONGLONG)g_period[2]); log_s(","); log_u((ULONGLONG)g_period[3]); log_s(","); log_u((ULONGLONG)g_period[4]);
        log_s(", KeepTextures "); log_s(g_trim_off ? "on" : "off"); log_s(", OwnCores "); log_s(g_cores_want ? "on" : "off"); log_s(", TextureChecks "); log_s(g_stream_on ? "on" : "off");
        log_s(", CompassMarks "); log_s(g_mark_ok && *g_mark_k < 1e6f ? "on" : "off"); log_s(", CrosshairCheck "); log_s(g_cross_on ? "on" : "off"); log_s(", NoFileWaits "); log_s(g_files_on ? "on" : "off"); log_s(", NoSlowReads "); log_s(g_reads_ok ? "on" : "off"));
}

/* ---- commands ---- */
static signed char g_set[6] = { 0, 1, 1, 1, 1, 1 }, g_now[6] = { 0, 0, 0, 0, 0, 0 };   /* wanted and applied: cores, textures, compass, crosshair, files, reads; applied once a whole file is read, so a setting that is off in KCDPerf.ini never touches the game */
static void sets_apply(void)
{
    if (g_set[1] != g_now[1]) textures_set(g_now[1] = g_set[1]);
    if (g_set[2] != g_now[2]) compass_set(g_now[2] = g_set[2]);
    if (g_set[3] != g_now[3]) crosshair_set(g_now[3] = g_set[3]);
    if (g_set[4] != g_now[4]) files_set(g_now[4] = g_set[4]);
    if (g_set[5] != g_now[5]) reads_set(g_now[5] = g_set[5]);
    if (g_set[0] != g_now[0]) cores_set(g_now[0] = g_set[0]);
}
static void run_line(char *p)
{
    char *v;
    while (*p == ' ' || *p == '\t') p++;
    if (!*p || *p == '#' || *p == ';' || *p == '[') return;
    if ((v = setting(p, "farshadows")) != NULL) { g_far_on = is_on(v, g_far_on); far_apply(); }
    else if ((v = setting(p, "farshadowframes")) != NULL) { int i = 0, n[3]; if (three(v, n)) { while (v[i] && i < (int)sizeof g_far_frames - 1) { g_far_frames[i] = v[i]; i++; } g_far_frames[i] = 0; } if (g_far_on || !three(v, n)) stagger_set(v); }
    else if ((v = setting(p, "keeptextures")) != NULL) trim_set(!is_on(v, g_trim_off));
    else if ((v = setting(p, "owncores")) != NULL) g_set[0] = is_on(v, g_set[0]);
    else if ((v = setting(p, "texturechecks")) != NULL) g_set[1] = is_on(v, g_set[1]);
    else if ((v = setting(p, "compassmarks")) != NULL) g_set[2] = is_on(v, g_set[2]);
    else if ((v = setting(p, "crosshaircheck")) != NULL) g_set[3] = is_on(v, g_set[3]);
    else if ((v = setting(p, "nofilewaits")) != NULL) g_set[4] = is_on(v, g_set[4]);
    else if ((v = setting(p, "noslowreads")) != NULL) g_set[5] = is_on(v, g_set[5]);
    else if ((v = setting(p, "cores")) != NULL) { int n = 0; while (*v >= '0' && *v <= '9') n = n * 10 + (*v++ - '0'); cores_limit(n); }
    else if (starts(p, "stagger")) { p += 7; while (*p == ' ' || *p == '\t' || *p == '=') p++; stagger_set(p); }
    else if (starts(p, "spread")) { p += 6; while (*p == ' ' || *p == '\t' || *p == '=') p++; g_spread = *p != '0'; LOG(log_s("spread: "); log_s(g_spread ? "on" : "off")); }
    else if (starts(p, "smart")) { p += 5; while (*p == ' ' || *p == '\t' || *p == '=') p++; smart_set(p); }
    else if (starts(p, "near")) { int n = 0; p += 4; while (*p == ' ' || *p == '\t' || *p == '=') p++; while (*p >= '0' && *p <= '9') n = n * 10 + (*p++ - '0'); g_period[1] = n < 1 ? 1 : n > 8 ? 8 : n; LOG(log_s("near: cascade 1 update every "); log_u((ULONGLONG)g_period[1]); log_s(" frames (smart mode)")); }
    else if (starts(p, "trim")) { p += 4; while (*p == ' ' || *p == '\t' || *p == '=') p++; trim_set(*p != '0'); }
    else if (starts(p, "move")) { p += 4; while (*p == ' ' || *p == '\t' || *p == '=') p++; g_move = parse_f(p); LOG(log_s("move limit x1000: "); log_u((ULONGLONG)(g_move * 1000))); }
    else if (starts(p, "mindot")) { p += 6; while (*p == ' ' || *p == '\t' || *p == '=') p++; g_mindot = parse_f(p); LOG(log_s("mindot x1000: "); log_u((ULONGLONG)(g_mindot * 1000))); }
#ifdef FILESTAT
    else if (starts(p, "filestat")) filestat_log();
#endif
#ifdef FILECHECK
    else if (starts(p, "filecheck")) LOG(log_s("filecheck: reads the same as the game's "); log_u((ULONGLONG)g_chk_same); log_s(", different "); log_u((ULONGLONG)g_chk_diff));
#endif
    else if (starts(p, "stats")) LOG(log_s("smart "); log_s(g_smart ? "on" : "off"); log_s(": cascade redraws/skips  c2 "); log_u(g_sc.upd[2]); log_s("/"); log_u(g_sc.skip[2]); log_s("  c3 "); log_u(g_sc.upd[3]); log_s("/"); log_u(g_sc.skip[3]); log_s("  c4 "); log_u(g_sc.upd[4]); log_s("/"); log_u(g_sc.skip[4]); log_s("; files unpacked before the lock: "); log_u((ULONGLONG)g_files_n); log_s(", reads from kept files: "); log_u((ULONGLONG)g_files_served));
    else LOG(log_s("unknown command: "); log_s(p));
}
static int g_cmd_stuck;
static int run_file(const WCHAR *path, int del)
{
    static char buf[32768]; char *p, *line;
    if (del) {                                          /* a command file that is still being written: next time */
        HANDLE h = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL); DWORD n;
        if (h == INVALID_HANDLE_VALUE) return 0;
        n = GetFileSize(h, NULL); CloseHandle(h); if (!n) return 0;
    }
    p = text_file(path, buf, sizeof buf, 0); if (!p) return 0;
    if (del && !DeleteFileW(path) && (!SetFileAttributesW(path, FILE_ATTRIBUTE_NORMAL) || !DeleteFileW(path))) { g_cmd_stuck = 1; LOG(log_s("KCDPerf.cmd cannot be deleted: it runs this once, then no more command files are read")); }
    while ((line = text_line(&p)) != NULL) run_line(line);
    return 1;
}
