@echo off
rem Build KCDPerf.asi with Microsoft's compiler. Run it in an "x64 Native Tools Command Prompt" of Visual Studio or the Build Tools.
cd /d "%~dp0"
if not exist out mkdir out
ml64 /nologo /c /Fo out\crosshair.obj parts\crosshair.asm || exit /b 1
cl /nologo /O2 /W4 /GS- /Gs9999999 /Oi- /LD /Fo:out\ /Fe:out\KCDPerf.asi kcd_perf.c out\crosshair.obj /link /NODEFAULTLIB /ENTRY:DllMain /DYNAMICBASE /NXCOMPAT /HIGHENTROPYVA /BASE:0x2a8030000 /BREPRO /DEBUG:NONE kernel32.lib
