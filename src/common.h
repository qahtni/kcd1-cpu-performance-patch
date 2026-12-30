/* What every part of the plugin uses. The work that all KCD1 mods share comes from kcd1-shared (the linked kcd_*.h files);
 * only the few lines that belong to this plugin are written here. */
#ifdef _MSC_VER                     /* Microsoft's compiler (build.bat) */
#include <intrin.h>
int _fltused = 0;                   /* no C runtime that would define it */
#ifndef __clang__
#define __attribute__(x)
#endif
#endif
#include "kcd_rt.h"
#include "kcd_same.h"
#include "kcd_plugin.h"
#include "kcd_files.h"
#include "kcd_settings.h"

/* ---- log and file names ---- */
static WCHAR g_dir[MAX_PATH + 8], g_log_path[MAX_PATH + 32], g_cmd_path[MAX_PATH + 32], g_ini_path[MAX_PATH + 32];
static int g_log_open; static char g_line[600]; static DWORD g_len; static CRITICAL_SECTION g_cs;
#include "kcd_log.h"
#include "kcd_log_file.h"
#define LOG(...) do { EnterCriticalSection(&g_cs); __VA_ARGS__; log_end(); LeaveCriticalSection(&g_cs); } while (0)
static void paths_init(HINSTANCE self)
{
    plugin_dir(self, g_dir);
    wcpy(g_log_path, g_dir, L"KCDPerf.log"); wcpy(g_cmd_path, g_dir, L"KCDPerf.cmd"); wcpy(g_ini_path, g_dir, L"KCDPerf.ini");
}

/* ---- the game ---- */
static BYTE *g_base;                /* WHGame.dll */
static volatile DWORD g_tid_main;   /* thread id of the main thread, written by the hooks that run on it */
#define KCD_STUB_FIRST 256          /* the first bytes of the stub page: the two jumps of far_shadows.c at +64 and +96 */
#include "kcd_sig.h"
#include "kcd_code.h"
#include "kcd_slot.h"

/* ---- time, and the log line of a part ---- */
static double g_ms;                                     /* milliseconds per performance counter tick */
static double now(void) { LARGE_INTEGER c; QueryPerformanceCounter(&c); return (double)c.QuadPart * g_ms; }
static void feature_log(const char *name, int on, const char *what) { LOG(log_s(name); log_s(on ? ": on" : ": off"); if (what) { log_s(", "); log_s(what); }); }
