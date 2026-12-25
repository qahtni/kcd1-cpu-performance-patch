@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem CPU Performance Patch BETA 1 - installer for Windows.
rem Double-click it in the extracted archive, wherever that is (for example Downloads).
rem It finds the game itself: in every Steam library, else in the GOG Galaxy and Epic default
rem folders. To pick a folder yourself, drag the game folder onto this file.
rem What it does (nothing else):
rem   1. Checks the game is closed.
rem   2. Copies install\KCDPerf.asi (the patch), install\KCDPerf.ini (its settings, kept if you
rem      already have one) and install\version.dll (Ultimate ASI Loader) to Bin\Win64, next to
rem      KingdomCome.exe. The loader goes in twice, as version.dll and as dinput8.dll (reason below).
rem      A different version.dll or dinput8.dll that is already there is left alone.
rem   3. Copies the uninstaller to the game folder as CPUPerformancePatch-Uninstall.bat.
rem   4. If the graphics card has 8 GB of video memory or more: asks whether to turn on the optional
rem      part "keep textures loaded" (KeepTextures in KCDPerf.ini).
rem No game file is changed. Windows needs no launch option: it loads version.dll from the game
rem folder by itself. Files are recognised by their exact size in bytes.
title CPU Performance Patch - install
set "ASI_SIZE=@ASI_SIZE@"
set "UAL_SIZE=@UAL_SIZE@"
set "SELF=%~dp0"
set "SELF=%SELF:~0,-1%"
set "ARG=%~1"
echo CPU Performance Patch BETA 1 - install
call :findgame
if not defined GAME goto :nogame
echo Game folder: "%GAME%"
tasklist /fi "imagename eq KingdomCome.exe" 2>nul | find /i "KingdomCome.exe" >nul && goto :running
if not exist "%SELF%\install\KCDPerf.asi" (set "ERR=install\KCDPerf.asi is missing from the extracted folder." & goto :fail)
if not exist "%SELF%\install\KCDPerf.ini" (set "ERR=install\KCDPerf.ini is missing from the extracted folder." & goto :fail)
if not exist "%SELF%\install\version.dll" (set "ERR=install\version.dll is missing from the extracted folder." & goto :fail)
call :size "%SELF%\install\KCDPerf.asi" SZ
if not "%SZ%"=="%ASI_SIZE%" (set "ERR=install\KCDPerf.asi is damaged. Download the mod again." & goto :fail)
call :size "%SELF%\install\version.dll" SZ
if not "%SZ%"=="%UAL_SIZE%" (set "ERR=install\version.dll is damaged. Download the mod again." & goto :fail)

copy /y /b "%SELF%\install\KCDPerf.asi" "%B%\KCDPerf.asi" >nul || goto :copyfail
del /q "%B%\KCDPerf.log" 2>nul
echo Plugin: %BN%\KCDPerf.asi copied.
if exist "%B%\KCDPerf.ini" (echo Settings: %BN%\KCDPerf.ini is already there. Kept.& goto :loader)
copy /y "%SELF%\install\KCDPerf.ini" "%B%\KCDPerf.ini" >nul || goto :copyfail
echo Settings: %BN%\KCDPerf.ini copied.
:loader
rem The loader goes in twice: on some PCs another program loads the Windows version.dll first and ours is skipped
rem (no KCDPerf.log, no error). The game also asks for dinput8.dll by name, so the same file under that name is the fallback.
set "CUR2="
if exist "%B%\dinput8.dll" call :size "%B%\dinput8.dll" CUR2
if defined CUR2 if not "%CUR2%"=="%UAL_SIZE%" (echo Loader: %BN%\dinput8.dll is already there and is a different file. Left alone.& goto :loader1)
copy /y /b "%SELF%\install\version.dll" "%B%\dinput8.dll" >nul || goto :copyfail
echo Loader: %BN%\dinput8.dll copied, a second copy of the loader.
:loader1
set "CUR="
if exist "%B%\version.dll" call :size "%B%\version.dll" CUR
if defined CUR if not "%CUR%"=="%UAL_SIZE%" goto :foreign
copy /y /b "%SELF%\install\version.dll" "%B%\version.dll" >nul || goto :copyfail
copy /y "%SELF%\install\Ultimate-ASI-Loader-LICENSE.txt" "%B%\Ultimate-ASI-Loader-LICENSE.txt" >nul 2>nul
echo Loader: %BN%\version.dll copied (Ultimate ASI Loader).
goto :uninstaller
:foreign
echo Loader: %BN%\version.dll is already there and is a different file. Left alone.
echo         If it is an ASI loader, the patch loads through it. Check %BN%\KCDPerf.log after a start.

:uninstaller
copy /y "%SELF%\Uninstall-Windows.bat" "%GAME%\CPUPerformancePatch-Uninstall.bat" >nul && echo Uninstaller copied to the game folder: CPUPerformancePatch-Uninstall.bat
call :keeptextures
echo.
echo Done. No launch options are needed on Windows. Start the game.
echo %BN%\KCDPerf.log then says "FarShadows on". Settings: %BN%\KCDPerf.ini (a text file).
echo.
pause
exit /b 0

:copyfail
set "ERR=Could not copy into %BN% (no permission?). Try right-click, Run as administrator."
goto :fail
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
echo Nothing more was changed.
echo.
pause
exit /b 1

:size
set "%~2=%~z1"
exit /b

rem The optional part: off, unless the user says yes. "trim 0" is the first name of KeepTextures = 1.
:keeptextures
set "INI=%B%\KCDPerf.ini"
findstr /r /i /c:"^ *KeepTextures *=* *1" /c:"^ *trim *=* *0" "%INI%" >nul 2>nul && (echo Keep textures loaded: already on in KCDPerf.ini.& exit /b)
rem Video memory of the biggest graphics card, from the driver's registry entry, in units of 256 MB (0 = could not be read).
set "VU=0"
for /f "tokens=3" %%V in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}" /s /v HardwareInformation.qwMemorySize 2^>nul ^| find "REG_QWORD"') do call :vram %%V
set /a GB=(VU+2)/4
if %VU% gtr 0 if %VU% lss 30 (echo Keep textures loaded: off. It needs a graphics card with 8 GB, this one has %GB% GB.& exit /b)
echo.
echo QUESTION: KEEP TEXTURES LOADED?
echo This optional part gives more fps in towns (6 to 10 %% on top of the rest). The game then uses
echo about 3 GB more video memory: 7 to 7.5 GB in total at 1080p, about 9 GB at 4K.
if %VU% equ 0 echo Your graphics card's memory could not be read. Say yes only if it has 8 GB or more.
if %VU% gtr 0 if %GB% lss 10 echo Your graphics card has %GB% GB. That is tight at 1080p and not enough at 4K. If the game stutters, turn it off again.
if %GB% geq 10 echo Your graphics card has %GB% GB, that is enough.
choice /c YN /n /m "Turn it on? Press Y or N: "
if not "%errorlevel%"=="1" (echo Keep textures loaded: off.& goto :keepend)
findstr /v /r /i /c:"^ *KeepTextures[ =]" /c:"^ *trim[ =]" "%INI%" > "%INI%.tmp"
>>"%INI%.tmp" echo KeepTextures = 1
move /y "%INI%.tmp" "%INI%" >nul && echo Keep textures loaded: ON.|| echo Could not change KCDPerf.ini.
:keepend
echo To change it later: KeepTextures = 0 or 1 in %BN%\KCDPerf.ini.
exit /b
:vram
set "H=%~1"
set "H=%H:~2,-7%"
if not defined H exit /b
set /a N=0x%H%
if %N% gtr %VU% set "VU=%N%"
exit /b

rem Game folder search: around this file, the dragged folder, then what Steam, GOG and Epic have written down themselves.
rem Sets GAME and B, the folder in Bin that holds KingdomCome.exe (its name differs: Win64, on Epic Win64MasterMasterEpicPGO).
:findgame
set "GAME=" & set "B="
call :trydir "%SELF%\..\.."
if defined GAME exit /b
call :trydir "%SELF%"
if defined ARG for %%S in ("" "\.." "\..\.." "\..\..\..") do call :trydir "%ARG%%%~S"
if defined GAME exit /b
set "STEAM="
for /f "tokens=2,*" %%A in ('reg query "HKCU\Software\Valve\Steam" /v SteamPath 2^>nul ^| find /i "SteamPath"') do set "STEAM=%%B"
if not defined STEAM set "STEAM=%ProgramFiles(x86)%\Steam"
set "STEAM=%STEAM:/=\%"
call :trylib "%STEAM%"
rem Steam writes this file in UTF-8: without the code page a library in a folder with letters like u-umlaut is not found.
set "CP="
for /f "tokens=2 delims=:." %%C in ('chcp') do set "CP=%%C"
chcp 65001 >nul 2>nul
if exist "%STEAM%\steamapps\libraryfolders.vdf" for /f usebackq^ tokens^=2^,4^ delims^=^" %%A in ("%STEAM%\steamapps\libraryfolders.vdf") do if /i "%%A"=="path" call :trylib "%%B"
if defined CP chcp %CP% >nul 2>nul
if defined GAME exit /b
rem GOG: the folder of every installed game is in the registry
for %%K in ("HKLM\SOFTWARE\WOW6432Node\GOG.com\Games" "HKLM\SOFTWARE\GOG.com\Games") do for /f "tokens=2,*" %%A in ('reg query %%K /s /v path 2^>nul ^| find "REG_SZ"') do call :trydir "%%B"
if defined GAME exit /b
rem Epic: one text file per installed game, with a line  "InstallLocation": "D:\\Games\\KingdomComeDeliverance",
if defined CP chcp 65001 >nul 2>nul
for %%F in ("%ProgramData%\Epic\EpicGamesLauncher\Data\Manifests\*.item") do for /f "tokens=2,3 delims=:" %%A in ('findstr /i "InstallLocation" "%%~fF" 2^>nul') do (set "L=%%A:%%B" & call :tryepic)
if defined CP chcp %CP% >nul 2>nul
if defined GAME exit /b
call :trydir "%ProgramFiles(x86)%\GOG Galaxy\Games\Kingdom Come Deliverance"
call :trydir "%ProgramFiles%\Epic Games\KingdomComeDeliverance"
exit /b
:trylib
if defined GAME exit /b
set "L=%~1"
set "L=%L:\\=\%"
call :trydir "%L%\steamapps\common\KingdomComeDeliverance"
exit /b
:tryepic
set "L=%L:"=%"
set "L=%L:,=%"
for /f "tokens=*" %%P in ("%L%") do set "L=%%P"
set "L=%L:\\=\%"
call :trydir "%L%"
exit /b
rem Any folder in Bin with KingdomCome.exe counts. With more than one the known names win: Epic's (some players have a
rem copy of it named Win64, but Epic starts its own), then Win64 (the others are backups such as "Win64 - Copy").
:trydir
if defined GAME exit /b
if exist "%~1\Bin\Win64MasterMasterEpicPGO\KingdomCome.exe" set "B=%~f1\Bin\Win64MasterMasterEpicPGO"
if not defined B if exist "%~1\Bin\Win64\KingdomCome.exe" set "B=%~f1\Bin\Win64"
if not defined B for /d %%V in ("%~1\Bin\*") do if exist "%%~fV\KingdomCome.exe" set "B=%%~fV"
if not defined B exit /b
set "GAME=%~f1"
for %%V in ("%B%") do set "BN=Bin\%%~nxV"
exit /b
