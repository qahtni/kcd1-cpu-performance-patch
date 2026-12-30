/* NoSlowReads */
static int g_reads_ok;
/* -- slow reads: 0x2ff2e4 copies the matrix of an object (rdi) into a mapped constant buffer (rbx) and then subtracts the camera position from its three position values, reading them back from
 *    that buffer. Under DXVK (Linux, Steam Deck) the buffer is graphics memory without cache: three reads per object and pass = 15 % of the render thread in a ride with many objects. The object
 *    still holds the same three values, so rbx becomes rdi in the three loads (one byte each). NVIDIA's Windows driver hands out normal memory: nothing to gain there, nothing lost. -- */
static const short SIG_POS[] = { 0xf3,0x0f,0x10,-1,0x0c, 0xf3,0x0f,0x5c,0x84,0x2e,0x9c,0x4e,0x00,0x00, 0xf3,0x0f,0x10,-1,0x1c, 0xf3,0x0f,0x11,0x43,0x0c, 0xf3,0x0f,0x5c,0x8c,0x2e,0xa0,0x4e,0x00,0x00,
    0xf3,0x0f,0x10,-1,0x2c, 0xf3,0x0f,0x11,0x4b,0x1c, 0xf3,0x0f,0x5c,0x84,0x2e,0xa4,0x4e,0x00,0x00, 0xf3,0x0f,0x11,0x43,0x2c, 0x8b,0x47,0x50 };
static void reads_set(int on)
{
    static const BYTE COPY[38] = { 0x0f,0x10,0x07, 0x0f,0x57,0xf6, 0x0f,0x11,0x03, 0x0f,0x10,0x4f,0x10, 0x0f,0x11,0x4b,0x10, 0x0f,0x10,0x47,0x20, 0x0f,0x11,0x43,0x20, 0x8b,0x47,0x50, 0x0f,0xba,0xe0,0x17, 0x72,0x0a, 0x41,0x83,0xfe,0x04 };
    static const BYTE AT[3] = { 3, 0x11, 0x24 }, GAME[3] = { 0x43, 0x4b, 0x43 }, OBJ[3] = { 0x47, 0x4f, 0x47 };   /* [rbx + ..] in graphics memory / [rdi + ..] in the object */
    static BYTE *at; static int looked; DWORD old; int i;
    if (!looked && on) {                                /* the copy from rdi to rbx has to be right in front */
        BYTE *a = g_text ? scan1(SIG_POS, NSIG(SIG_POS), "object position") : NULL; looked = 1;
        if (a && same(a - 0xc3, COPY, 38) && a[AT[0]] == GAME[0] && a[AT[1]] == GAME[1] && a[AT[2]] == GAME[2]) at = a;
    }
    if (at && VirtualProtect(at, 0x28, PAGE_EXECUTE_READWRITE, &old)) {
        for (i = 0; i < 3; i++) *(volatile BYTE *)(at + AT[i]) = on ? OBJ[i] : GAME[i];                           /* single bytes: every mix of old and new gives the same values */
        FlushInstructionCache(GetCurrentProcess(), at, 0x28);
    }
    g_reads_ok = at && at[3] == OBJ[0]; feature_log("no slow reads", g_reads_ok, on && !g_reads_ok ? "code not found, like the game" : NULL);
}
