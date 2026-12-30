/* TextureChecks */
#define X (-1)
static const short SIG_STREAM[] = { 0x32,0xd2, 0x4d,0x8b,0xc7, 0x48,0x8b,0xcb, 0xe8,X,X,X,X, 0x4c,0x63,0x93,X,X,0x00,0x00, 0x45,0x33,0xc9, 0x33,0xff };   /* 0x3f8690: ProcessObjectsStreaming priorities (this, 0, pass) */
static const short SIG_SLICE[]  = { 0xf3,0x0f,0x10,0x0d,X,X,X,X, 0xf3,0x0f,0x10,0x50,X, 0xf3,0x0f,0x10,0x81,X,X,0x00,0x00, 0xf3,0x0f,0x58,0xd2 };             /* in it: movss xmm2, [cvars + e_StreamPredictionUpdateTimeSlice] */
#undef X
/* -- texture and object priorities: e_StreamPredictionUpdateTimeSlice (0.4 ms) is spent per FRAME, so at 140 fps this pass works 3.5 times as much as at 40.
 *    Here the slice belongs to 25 ms of real time; at 40 fps and below nothing changes. Full passes (after loading) are left alone. -- */
typedef void (*PFN_Stream)(void *self, BYTE full, void *pass);
static PFN_Stream g_stream_orig; static volatile LONG g_stream_on; static int g_slice_off = -1; static double g_stream_t;
static void my_stream(void *self, BYTE full, void *pass)
{
    double t = now(), dt = g_stream_t > 0 ? t - g_stream_t : 25; float *slice, old; BYTE *cv = *g_cv_pp;
    g_stream_t = t; g_tid_main = GetCurrentThreadId();
    if (!g_stream_on || full || !cv || dt >= 25) { g_stream_orig(self, full, pass); return; }
    slice = (float *)(void *)(cv + g_slice_off); old = *slice; *slice = old * (float)(dt < 2.5 ? 0.1 : dt / 25);
    g_stream_orig(self, full, pass); *slice = old;
}
static void textures_set(int on)
{
    static int looked;
    if (!looked && on) {
        BYTE *a, *b; looked = 1; a = g_text ? scan1(SIG_STREAM, NSIG(SIG_STREAM), "priority call") : NULL; b = g_text ? scan1(SIG_SLICE, NSIG(SIG_SLICE), "priority time slice") : NULL;
        if (a && b && g_cv_pp && b > rel32(a + 9) && b < rel32(a + 9) + 0x200) { g_slice_off = (signed char)b[12]; g_stream_orig = (PFN_Stream)(void *)rel32(a + 9); if (!patch5(a + 8, 0xe8, jump_to((void *)my_stream))) g_stream_orig = NULL; }
    }
    g_stream_on = on && g_stream_orig; feature_log("texture checks", g_stream_on, on && !g_stream_orig ? "code not found, like the game" : NULL);
}
