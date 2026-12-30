@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem CPU Performance Patch BETA 2 - uninstaller for Windows.
rem Works from the game folder (the installer leaves a copy there as CPUPerformancePatch-Uninstall.bat)
rem or from the extracted archive (it then finds the game the same way the installer does; or drag
rem the game folder onto this file).
rem What it does:
rem   1. Deletes Bin\Win64\KCDPerf.asi, KCDPerf.ini, KCDPerf.log and KCDPerf.cmd.
rem   2. Deletes Bin\Win64\version.dll and dinput8.dll if they are the loader this mod installed and
rem      no other .asi plugin is left there or in its plugin folders (another plugin would still need them).
rem   3. Deletes CPUPerformancePatch-Uninstall.bat from the game folder.
title CPU Performance Patch - uninstall
set "UAL_SIZE=@UAL_SIZE@"
set "SELF=%~dp0"
set "SELF=%SELF:~0,-1%"
set "ARG=%~1"
rem the copy in the game folder is only for the game it lies in: if that one is gone, no other copy may lose the mod
if not defined ARG if /i "%~n0"=="CPUPerformancePatch-Uninstall" set "ARG=%SELF%"
echo CPU Performance Patch BETA 2 - uninstall
call :findgame
if not defined GAME goto :nogame
rem the same name for lines inside brackets, where a ) in it would end the block
set "BNE=%BN:)=^)%"
echo Game folder: "%GAME%"
tasklist /fi "imagename eq KingdomCome.exe" 2>nul | find /i "KingdomCome.exe" >nul && goto :running

set "LEFT="
for %%F in (KCDPerf.asi KCDPerf.ini KCDPerf.log KCDPerf.cmd KCDPerf.frames) do if exist "%B%\%%F" del /f /q "%B%\%%F" >nul 2>nul
if exist "%B%\KCDPerf.ini" set "LEFT=1"
if exist "%B%\KCDPerf.asi" (set "ERR=Could not delete %BN%\KCDPerf.asi. Try right-click, Run as administrator." & goto :fail)
echo Plugin: %BN%\KCDPerf.asi removed.
set "OTHER="
if exist "%B%\*.asi" set "OTHER=1"
rem the loader also looks in these folders and in every folder inside them
for %%D in (scripts plugins update) do dir /s /b /a-d "%B%\%%D\*.asi" >nul 2>nul && set "OTHER=1"
set "CUR2="
if exist "%B%\dinput8.dll" for %%F in ("%B%\dinput8.dll") do set "CUR2=%%~zF"
if "%CUR2%"=="%UAL_SIZE%" if not defined OTHER call :delloader dinput8.dll
if not exist "%B%\version.dll" (echo Loader: no version.dll there.& goto :done)
for %%F in ("%B%\version.dll") do set "CUR=%%~zF"
if not "%CUR%"=="%UAL_SIZE%" (echo Loader: %BNE%\version.dll is not the file this mod installs. Left alone.& goto :done)
if defined OTHER (echo Loader: another .asi plugin is still in %BNE%. The loader is left in place for it.& goto :done)
call :delloader version.dll
if not exist "%B%\version.dll" del /f /q "%B%\Ultimate-ASI-Loader-LICENSE.txt" >nul 2>nul

:done
if defined LEFT (set "ERR=Not everything in %BN% could be deleted. Close the game and other programs that use it, or try right-click, Run as administrator." & goto :fail)
echo.
echo Done. The game draws its far shadows and streams its textures the stock way again.
echo.
pause
if /i "%SELF%"=="%GAME%" goto :delself
del /q "%GAME%\CPUPerformancePatch-Uninstall.bat" 2>nul
exit /b 0
:delself
(goto) 2>nul & del /q "%~f0"

:nogame
set "ERR=Kingdom Come: Deliverance not found. Drag the game folder (the one with Bin, Data and Engine) onto this file."
goto :fail
:running
set "ERR=The game is running. Close it first."
:fail
echo.
setlocal EnableDelayedExpansion
echo ERROR: !ERR!
endlocal
echo.
pause
exit /b 1

:delloader
del /f /q "%B%\%~1" >nul 2>nul
if exist "%B%\%~1" (set "LEFT=1" & echo Loader: %BNE%\%~1 could not be deleted.) else echo Loader: %BNE%\%~1 removed.
exit /b

rem Game folder search: around this file, the dragged folder, then what Steam, GOG and Epic have written down themselves.
rem Sets GAME and B, the folder in Bin that holds KingdomCome.exe (its name differs: Win64, on Epic Win64MasterMasterEpicPGO).
@KCD_FINDGAME@
