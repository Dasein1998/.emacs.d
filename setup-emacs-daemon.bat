@echo off
setlocal EnableDelayedExpansion
REM ============================================================================
REM  Emacs daemon setup for Windows
REM
REM  Creates two shortcuts:
REM    1. Startup folder : runemacs.exe --daemon            (auto-start on logon)
REM    2. Desktop        : emacsclientw.exe -c -n -a "..."  (instant file opening)
REM
REM  Usage:
REM      setup-emacs-daemon.bat          install
REM      setup-emacs-daemon.bat /u       uninstall (removes only these 2 links)
REM
REM  Administrator privileges are NOT required.
REM  If Emacs lives elsewhere, edit EMACS_BIN below.
REM ============================================================================

set "EMACS_BIN=C:\Users\Dasein\scoop\apps\emacs\current\bin"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

set "EMACS_EXE=%EMACS_BIN%\runemacs.exe"
set "CLIENT_EXE=%EMACS_BIN%\emacsclientw.exe"
set "TMPF=%TEMP%\ed_folder.txt"

if /i "%~1"=="/u" goto :uninstall

echo.
echo   Emacs Daemon Setup
echo   ============================================================
echo.

if not exist "%PS%" goto :nops
if not exist "%EMACS_EXE%" goto :noemacs
if not exist "%CLIENT_EXE%" goto :noclient

echo   Emacs binary   : %EMACS_BIN%
call :folders
echo   Startup folder : %STARTUP_DIR%
echo   Desktop folder : %DESKTOP_DIR%
echo.

REM --- 1/2 : daemon autostart -------------------------------------------------
set "LNK_PATH=%STARTUP_DIR%\Emacs Daemon.lnk"
set "LNK_TARGET=%EMACS_EXE%"
set "LNK_ARGS=--daemon"
set "LNK_WORKDIR=%EMACS_BIN%"
set "LNK_DESC=Start the Emacs daemon in the background"
call :mkshortcut
if errorlevel 1 goto :failed
echo   [1/2] Startup shortcut ..... OK

REM --- 2/2 : emacsclient launcher ---------------------------------------------
set "LNK_PATH=%DESKTOP_DIR%\Emacs.lnk"
set "LNK_TARGET=%CLIENT_EXE%"
set "LNK_ARGS=-c -n -a "%EMACS_EXE% --daemon""
set "LNK_WORKDIR=%EMACS_BIN%"
set "LNK_DESC=Open with Emacs, instantly (via emacsclient)"
call :mkshortcut
if errorlevel 1 goto :failed
echo   [2/2] Desktop shortcut ..... OK

echo.
echo   ============================================================
echo   Installed. Emacs will now start automatically with Windows.
echo.

choice /c YN /n /t 20 /d Y /m "   Start the Emacs daemon right now? [Y/N] "
if errorlevel 2 goto :eof

echo.
echo   Starting daemon, first start takes a few seconds...
start "" "%EMACS_EXE%" --daemon
"%PS%" -NoProfile -Command "Start-Sleep -Seconds 8"
echo   Done. Double-click the Emacs icon on your desktop to test.
echo.
pause
goto :eof

REM ============================================================================
REM  Helpers
REM ============================================================================

:mkshortcut
"%PS%" -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; try { $w=New-Object -ComObject WScript.Shell; $s=$w.CreateShortcut($env:LNK_PATH); $s.TargetPath=$env:LNK_TARGET; $s.Arguments=$env:LNK_ARGS; $s.WorkingDirectory=$env:LNK_WORKDIR; $s.Description=$env:LNK_DESC; $s.IconLocation=$env:LNK_TARGET+',0'; $s.Save() } catch { Write-Host $_.Exception.Message; exit 1 }"
exit /b %ERRORLEVEL%

:folders
"%PS%" -NoProfile -Command "[Environment]::GetFolderPath('Startup') | Out-File -FilePath '%TMPF%' -Encoding ascii -NoNewline"
set /p STARTUP_DIR=<"%TMPF%"
"%PS%" -NoProfile -Command "[Environment]::GetFolderPath('Desktop') | Out-File -FilePath '%TMPF%' -Encoding ascii -NoNewline"
set /p DESKTOP_DIR=<"%TMPF%"
if exist "%TMPF%" del "%TMPF%" >nul 2>&1
exit /b 0

REM ============================================================================
REM  Error handlers
REM ============================================================================

:nops
echo   [FAIL] PowerShell not found:
echo          %PS%
echo.
pause
exit /b 1

:noemacs
echo   [FAIL] runemacs.exe not found:
echo          %EMACS_EXE%
echo.
echo   Edit EMACS_BIN at the top of this script, then run again.
echo.
pause
exit /b 1

:noclient
echo   [FAIL] emacsclientw.exe not found:
echo          %CLIENT_EXE%
echo.
pause
exit /b 1

:failed
echo.
echo   [FAIL] Could not create the shortcut, see message above.
echo.
pause
exit /b 1

:uninstall
echo.
echo   Emacs Daemon Uninstall
echo   ============================================================
echo.
call :folders
del /f /q "%STARTUP_DIR%\Emacs Daemon.lnk" >nul 2>&1
echo   Removed : %STARTUP_DIR%\Emacs Daemon.lnk
del /f /q "%DESKTOP_DIR%\Emacs.lnk" >nul 2>&1
echo   Removed : %DESKTOP_DIR%\Emacs.lnk
echo.
echo   Note: this does not stop a daemon that is already running.
echo   To stop it, run   M-x kill-emacs   inside Emacs.
echo.
pause
exit /b 0
