/* KeepTextures */
/* ---- texture streamer: CPlanningTextureStreamer::TrimTexture (Steam 1.9.8: 0x37c880) searches the whole list of
 * trimmable textures for one in the same pool, on nearly every mip request, because the pool-item probe before it
 * can never succeed in this build. `trim 0` makes it return false at once: its first instruction (5 bytes) becomes a jump
 * to "xor eax,eax; ret". The request then takes the normal allocate path; the streamer's own memory-pressure trim stays. ---- */
static const BYTE TRIM_SIG[48] = { 0x48,0x89,0x5c,0x24,0x08,0x48,0x89,0x6c,0x24,0x10,0x48,0x89,0x74,0x24,0x18,0x48,0x89,0x7c,0x24,0x20,0x41,0x54,0x41,0x56,0x41,0x57,0x48,0x83,0xec,0x20,
    0x4d,0x8b,0x18,0x45,0x33,0xe4,0x49,0x8b,0xd9,0x4d,0x8b,0xf0,0x8b,0xf2,0x41,0x8b,0xec,0x41 };
static BYTE *g_trim_fn; static int g_trim_looked, g_trim_off;
static void trim_set(int stock)
{
    static const BYTE NO[3] = { 0x31,0xc0,0xc3 }; static BYTE *no; BYTE j[5];
    if (!g_trim_looked && g_text) { short pat[48]; int i; g_trim_looked = 1; for (i = 0; i < 48; i++) pat[i] = TRIM_SIG[i]; g_trim_fn = scan1(pat, 48, "texture trim search"); }
    if (g_trim_fn && !no) no = emit(NO, 3);
    if (!g_trim_fn || !no) { LOG(log_s("trim: not available")); return; }
    j[0] = 0xe9; put32(j + 1, (INT64)(ULONG_PTR)no - (INT64)(ULONG_PTR)(g_trim_fn + 5));
    if (!same(g_trim_fn, g_trim_off ? j : TRIM_SIG, 5)) { LOG(log_s("trim: code differs, not changed")); return; }
    if (!code_set(g_trim_fn, stock ? TRIM_SIG : j, 5)) return;
    g_trim_off = !stock;
    LOG(log_s("trim: texture trim search "); log_s(stock ? "stock" : "off"); log_s(" at WHGame.dll+"); log_x((ULONG_PTR)(g_trim_fn - g_base)));
}
