/* KCDPerf BETA 2 - performance plugin (ASI) for Kingdom Come: Deliverance (KCD1), Steam 1.9.8 WHGame.dll.
 * The code sites in WHGame.dll are found by byte signatures; each must match exactly once, otherwise nothing is changed,
 * so other builds of the game either work or are left untouched.
 * Files, all next to the .asi: KCDPerf.ini (read at start), KCDPerf.cmd (polled every 0.2 s, deleted after it ran),
 * KCDPerf.log (what the plugin did). Both command files hold one command per line; '#', ';' and '[' start a comment line.
 * Settings in KCDPerf.ini (upper or lower case, "name = value" or "name value"):
 *   FarShadows 0|1         1: smart 1 with the periods of FarShadowFrames; 0: smart 0 and stagger 2,2,2 = the stock game
 *   FarShadowFrames a,b,c  the periods, same as stagger; only stored while FarShadows is 0
 *   KeepTextures 0|1       1 = trim 0, 0 = trim 1
 *   OwnCores 0|1           1: main and render thread get a physical core each, all other threads of the game share the rest. Only
 *                          with at least 6 fast cores that run two threads each, and only when nothing else has set the cores
 *   TextureChecks 0|1      1: the pass that sorts objects and textures for loading gets its time slice per 25 ms, not per frame
 *   CompassMarks 0|1       1: a far compass mark is sent to the interface again after 3 % of its distance, not after 1 m
 *   CrosshairCheck 0|1     1: "what is under the crosshair" runs at most every 12 ms, not every frame
 *   NoSlowReads 0|1        1: the position of every drawn object is read from the object, not back from graphics memory (same values)
 *   NoFileWaits 0|1        1: a big packed file is unpacked before the game locks its table of open files, not while it is locked
 * Commands (the settings' first names, still accepted in KCDPerf.ini, and tuning values):
 *   stagger a,b,c   update period in frames of sun shadow cascades 2,3,4 (1-64; stock 2,2,2; needs e_ShadowsSparseGSMUpdate 1)
 *   smart 0|1       1: the plugin decides per frame which far cascade is redrawn: a skipped cascade also keeps its old
 *                   projection (stock recomputes it every frame), and a cascade is redrawn early (but not more often than
 *                   every 2nd frame) when the camera moved or turned more than the limits below
 *   spread 0|1      smart: at most one of the cascades 3 and 4 is redrawn per frame, the other waits a frame
 *   near n          smart: update period of cascade 1 (1-8; stock 1 = every frame)
 *   move f          smart: redraw when the camera moved more than f x the cascade's box size (default 0.05)
 *   mindot f        smart: redraw when dot(view direction now, at the last redraw) is below f (default 0.985 = 10 degrees)
 *   trim 0|1        0: the texture streamer's trim search (searched the whole trimmable list on nearly every mip request)
 *                   returns at once; 1: stock
 *   cores n         testing: act as if the CPU had only its first n cores (0 = all)
 *   stats           write the smart setting, the redraw/skip counts of cascades 2-4 and the number of files unpacked early to KCDPerf.log
 * Built-in defaults, applied at start before KCDPerf.ini: stagger 2,8,16 and smart 1 (spread on, trim stock),
 * TextureChecks, CompassMarks, CrosshairCheck, NoFileWaits and NoSlowReads on, OwnCores off.
 *
 * The source: common.h = the work every KCD1 mod has to do (mostly from kcd1-shared), parts/ = what this mod changes in the game,
 * one file for each setting, settings.c = which line switches which part. This file puts them together and starts them.
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>

#define TITLE "KCDPerf BETA 2"

#include "common.h"
#include "parts/far_shadows.c"
#include "parts/keep_textures.c"
#include "parts/texture_checks.c"
#include "parts/compass.c"
#include "parts/crosshair.c"
#include "parts/file_waits.c"
#include "parts/slow_reads.c"
#include "parts/own_cores.c"
#include "settings.c"

static DWORD WINAPI worker(LPVOID arg)
{
    int i;
    (void)arg;
    for (i = 0; i < 600 && !(g_base = (BYTE *)GetModuleHandleW(L"WHGame.dll")); i++) Sleep(100);
    if (!g_base) { LOG(log_s("WHGame.dll not loaded after 60 s: nothing changed")); return 0; }
    LOG(log_s("WHGame.dll at "); log_x((ULONG_PTR)g_base));
    shadows_start();
    { LARGE_INTEGER f; QueryPerformanceFrequency(&f); g_ms = 1000.0 / (double)f.QuadPart; }
    run_file(g_ini_path, 0); sets_apply(); settings_log();
    for (;;) { Sleep(200); if (!g_cmd_stuck && run_file(g_cmd_path, 1)) sets_apply(); cores_tick(); }
}
BOOL WINAPI DllMain(HINSTANCE self, DWORD reason, LPVOID reserved)
{
    (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        HANDLE th;
        DisableThreadLibraryCalls(self); plugin_pin((void *)worker);
        InitializeCriticalSection(&g_cs); InitializeCriticalSection(&g_kcs); paths_init(self);
        if (!plugin_first(L"KCDPerf")) { g_log_open = 1; LOG(log_s(TITLE); log_s(": another copy of KCDPerf.asi is already loaded, this one does nothing. Delete one of them.")); return TRUE; }   /* g_log_open: add to the first copy's log, do not empty it */
        LOG(log_s(TITLE));
        th = CreateThread(NULL, 0, worker, NULL, 0, NULL); if (th) CloseHandle(th);
    }
    return TRUE;
}
