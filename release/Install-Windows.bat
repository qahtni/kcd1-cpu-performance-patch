@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem CPU Performance Patch BETA 2 - installer for Windows.
rem Double-click it in the extracted archive, wherever that is (for example Downloads).
rem It finds the game itself: around this file, in every Steam library, else where GOG Galaxy and Epic
rem say they put it. To pick a folder yourself, drag the game folder onto this file.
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
echo CPU Performance Patch BETA 2 - install
call :findgame
if not defined GAME goto :nogame
rem the same name for lines inside brackets, where a ) in it would end the block
set "BNE=%BN:)=^)%"
echo Game folder: "%GAME%"
tasklist /fi "imagename eq KingdomCome.exe" 2>nul | find /i "KingdomCome.exe" >nul && goto :running
if not exist "%SELF%\install\KCDPerf.asi" (set "ERR=install\KCDPerf.asi is missing from the extracted folder." & goto :fail)
if not exist "%SELF%\install\KCDPerf.ini" (set "ERR=install\KCDPerf.ini is missing from the extracted folder." & goto :fail)
if not exist "%SELF%\install\version.dll" (set "ERR=install\version.dll is missing from the extracted folder." & goto :fail)
for %%F in ("%SELF%\install\KCDPerf.asi") do set "SZ=%%~zF"
if not "%SZ%"=="%ASI_SIZE%" (set "ERR=install\KCDPerf.asi is damaged. Download the mod again." & goto :fail)
for %%F in ("%SELF%\install\version.dll") do set "SZ=%%~zF"
if not "%SZ%"=="%UAL_SIZE%" (set "ERR=install\version.dll is damaged. Download the mod again." & goto :fail)

rem The old file goes first: a write-protected one would stop the copy, and a link (mod managers place links to their
rem own store) would be written through, into the file in the other folder.
if exist "%B%\KCDPerf.asi" del /f /q "%B%\KCDPerf.asi" >nul 2>nul
copy /y /b "%SELF%\install\KCDPerf.asi" "%B%\KCDPerf.asi" >nul || goto :copyfail
del /q "%B%\KCDPerf.log" 2>nul
echo Plugin: %BN%\KCDPerf.asi copied.
if exist "%B%\KCDPerf.ini" (echo Settings: %BNE%\KCDPerf.ini is already there. Kept.& goto :loader)
copy /y "%SELF%\install\KCDPerf.ini" "%B%\KCDPerf.ini" >nul || goto :copyfail
echo Settings: %BN%\KCDPerf.ini copied.
:loader
rem The loader goes in twice: on some PCs another program loads the Windows version.dll first and ours is skipped
rem (no KCDPerf.log, no error). The game also asks for dinput8.dll by name, so the same file under that name is the fallback.
set "CUR2="
if exist "%B%\dinput8.dll" for %%F in ("%B%\dinput8.dll") do set "CUR2=%%~zF"
if defined CUR2 if not "%CUR2%"=="%UAL_SIZE%" (echo Loader: %BNE%\dinput8.dll is already there and is a different file. Left alone.& goto :loader1)
if defined CUR2 del /f /q "%B%\dinput8.dll" >nul 2>nul
copy /y /b "%SELF%\install\version.dll" "%B%\dinput8.dll" >nul || goto :copyfail
echo Loader: %BN%\dinput8.dll copied, a second copy of the loader.
:loader1
set "CUR="
if exist "%B%\version.dll" for %%F in ("%B%\version.dll") do set "CUR=%%~zF"
if defined CUR if not "%CUR%"=="%UAL_SIZE%" goto :foreign
if defined CUR del /f /q "%B%\version.dll" >nul 2>nul
copy /y /b "%SELF%\install\version.dll" "%B%\version.dll" >nul || goto :copyfail
del /f /q "%B%\Ultimate-ASI-Loader-LICENSE.txt" >nul 2>nul
copy /y "%SELF%\install\Ultimate-ASI-Loader-LICENSE.txt" "%B%\Ultimate-ASI-Loader-LICENSE.txt" >nul 2>nul
echo Loader: %BN%\version.dll copied (Ultimate ASI Loader).
goto :uninstaller
:foreign
echo Loader: %BN%\version.dll is already there and is a different file. Left alone.
echo         If it is an ASI loader, the patch loads through it. Check %BN%\KCDPerf.log after a start.

:uninstaller
del /f /q "%GAME%\CPUPerformancePatch-Uninstall.bat" >nul 2>nul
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

rem The optional part: off, unless the user says yes. "trim 0" is the first name of KeepTextures = 1.
:keeptextures
set "INI=%B%\KCDPerf.ini"
rem The last line with that name counts (AT = its number). "type" also reads a file that an editor saved as Unicode.
set "AT=" & set "KN=" & set "KV=" & set "ON="
for /f "tokens=1-3 delims=:= " %%N in ('type "%INI%" ^| findstr /n /r /i /c:"^ *KeepTextures[ =]" /c:"^ *trim[ =]"') do (set "AT=%%N" & set "KN=%%O" & set "KV=%%P")
if not defined KV goto :keepread
if /i "%KN%"=="trim" if "%KV:~0,1%"=="0" set "ON=1"
if /i "%KN%"=="KeepTextures" set "ON=1"
if /i "%KN%"=="KeepTextures" for %%Z in (0 n f) do if /i "%KV:~0,1%"=="%%Z" set "ON="
if /i "%KN%"=="KeepTextures" if /i "%KV:~0,2%"=="of" set "ON="
if defined ON (echo Keep textures loaded: already on in KCDPerf.ini.& exit /b)
:keepread
rem Video memory of the biggest graphics card, from the driver's registry entry, in units of 256 MB (0 = could not be read).
set "VU=0"
for /f "tokens=3" %%V in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}" /s /v HardwareInformation.qwMemorySize 2^>nul ^| find "REG_QWORD"') do call :vram %%V
set /a GB=(VU+2)/4
if %VU% gtr 0 if %VU% lss 30 (echo Keep textures loaded: off. It needs a graphics card with 8 GB, the biggest one found here has %GB% GB.& exit /b)
echo.
echo QUESTION: KEEP TEXTURES LOADED?
echo This optional part gives more fps in towns (6 to 10 %% on top of the rest). The game then uses
echo about 3 GB more video memory: 7 to 7.5 GB in total at 1080p, about 9 GB at 4K.
if %VU% equ 0 echo Your graphics card's memory could not be read. Say yes only if it has 8 GB or more.
if %VU% gtr 0 if %GB% lss 10 echo The biggest graphics card found here has %GB% GB. That is tight at 1080p and not enough at 4K. If the game stutters, turn it off again.
if %GB% geq 10 echo The biggest graphics card found here has %GB% GB, that is enough.
choice /c YN /n /m "Turn it on? Press Y or N: "
if not "%errorlevel%"=="1" (echo Keep textures loaded: off.& goto :keepend)
rem The line is changed where it stands, everything else is copied as it is. The new file only takes the place of the
rem old one when it has all its lines.
rem First cut the line number off, then print: cmd splits "echo.!LN:*:=!" at the = sign and writes nonsense.
set "N1=0" & set "N2=0"
(for /f "delims=" %%L in ('type "%INI%" ^| findstr /n "^"') do (
  set "LN=%%L"
  setlocal EnableDelayedExpansion
  for /f "delims=:" %%N in ("!LN!") do if "%%N"=="%AT%" (echo KeepTextures = 1) else (set "LN=!LN:*:=!" & echo.!LN!)
  endlocal
)) > "%INI%.tmp"
if not defined AT >>"%INI%.tmp" echo KeepTextures = 1
for /f %%N in ('type "%INI%" ^| find /c /v ""') do set "N1=%%N"
for /f %%N in ('type "%INI%.tmp" ^| find /c /v ""') do set "N2=%%N"
if not defined AT set /a N1+=1
if not "%N1%"=="%N2%" goto :keepfail
if %N2% lss 1 goto :keepfail
move /y "%INI%.tmp" "%INI%" >nul 2>nul || goto :keepfail
echo Keep textures loaded: ON.
goto :keepend
:keepfail
del /q "%INI%.tmp" 2>nul
echo Could not change KCDPerf.ini. It is as it was. Write KeepTextures = 1 into it yourself.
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
@KCD_FINDGAME@
