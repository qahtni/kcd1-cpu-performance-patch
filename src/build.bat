@mkdir out
cl /nologo /O2 /W4 /GS- /Gs9999999 /Oi- /LD /Fo:out\ /Fe:out\KCDPerf.asi kcd_perf.c /link /NODEFAULTLIB /ENTRY:DllMain /DYNAMICBASE /NXCOMPAT /HIGHENTROPYVA /BASE:0x2a8030000 /BREPRO /DEBUG:NONE kernel32.lib
