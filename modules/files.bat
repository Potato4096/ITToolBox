@echo off
rem ================================================================
rem  modules\files.bat - file tools section
rem  Module contract: see the header of modules\system.bat.
rem
rem  How the totals are read: the last two lines of dir /s /-c are the
rem  summary, the second to last holds the file count and the third field
rem  of the last one is the free space. Field positions are the same on
rem  every language, so nothing has to be keyword matched - matching the
rem  labels directly would break on a localised system anyway.
rem
rem  Two of the items are Explorer display switches (extensions, hidden
rem  files). They are per user settings under HKCU, so no elevation is
rem  involved, and they are plain DWORD values:
rem      HideFileExt  0 = extensions shown, 1 = hidden
rem      Hidden       1 = hidden items shown, 2 = hidden
rem  Both items only ever set the shown value, never the hidden one.
rem  Explorer reads them when it builds a view, so a change needs either
rem  a refreshed window or a shell restart; the page offers the restart
rem  as an explicit, default-no question instead of doing it silently.
rem ================================================================

set "IT_MENU_TITLE=%L_FS_TITLE%"
set "IT_MENU_HINT=%L_FS_HINT%"
set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=%L_FS_1N%"
set "IT_MENU_1_DESC=%L_FS_1D%"
set "IT_MENU_2_NAME=%L_FS_2N%"
set "IT_MENU_2_DESC=%L_FS_2D%"
set "IT_MENU_3_NAME=%L_FS_3N%"
set "IT_MENU_3_DESC=%L_FS_3D%"
set "IT_MENU_4_NAME=%L_FS_4N%"
set "IT_MENU_4_DESC=%L_FS_4D%"
set "IT_MENU_5_NAME=%L_FS_5N%"
set "IT_MENU_5_DESC=%L_FS_5D%"
set "IT_MENU_6_NAME=%L_MAIN%"
set "IT_MENU_6_KEY=B"
set "IT_MENU_6_DESC="

set "IT_ADV=HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="6" goto :EOF
goto :ACT_%S%

rem ---------------------------------------------------------------- listing
rem Both lookups now work on a folder the user names, not on wherever the
rem tool happens to be started from: the working directory of a double
rem click is the tool's own folder, which is never the folder a teacher
rem wants to count. Nothing is remembered between the two - each asks.
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_1N%"
call :AskDir
if not errorlevel 1 goto :ACT_1_Go
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_Go
echo.
echo   %L_FS_DIR%	!IT_FS_DIR!
echo.
dir /b "!IT_FS_DIR!"
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_2N%"
call :AskDir
if not errorlevel 1 goto :ACT_2_Go
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Go
echo.
echo   %L_FS_DIR%	!IT_FS_DIR!
echo.
echo   %C_DESC%%L_FS_SCAN%%C_RST%
echo.

rem dir /s prints one summary after each subdirectory, only the last two
rem lines are the whole tree. Dump to a temp file first, then roll the
rem last two non empty lines into _P1 / _P2. The path travels as an
rem argument instead of a cd, so the page can still print the folder it
rem just counted and the caller's position is left alone.
set "DR=%TEMP%\itb_dirsum.txt"
dir /s /-c "!IT_FS_DIR!" > "%DR%" 2>nul
set "_P1="
set "_P2="
if exist "%DR%" for /f "usebackq delims=" %%a in ("%DR%") do if not "%%a"=="" call :Push "%%a"
if exist "%DR%" del /f /q "%DR%" >nul 2>&1

if not defined _P2 echo   %L_FS_FAIL%
if not defined _P2 goto :ACT_2_End

rem A summary line looks like "  123 File(s)   4567890 bytes": field 1 is
rem the count, field 3 the byte count. Only the positions are used.
set "_FC="
set "_SZ="
set "_DC="
for /f "tokens=1,3" %%a in ("%_P1%") do set "_FC=%%a" & set "_SZ=%%b"
for /f "tokens=1" %%a in ("%_P2%") do set "_DC=%%a"

echo   %L_FS_FCOUNT%	%_FC%  %L_FS_UNIT%
if not defined _SZ goto :ACT_2_NoSize
set "_MB=%_SZ:~0,-6%"
if not defined _MB set "_MB=0"
echo   %L_FS_FSIZE%	%_MB% MB   (%_SZ% %L_I_DISK_BYTES%)
:ACT_2_NoSize
echo   %L_FS_DCOUNT%	%_DC%  %L_FS_UNIT%

:ACT_2_End
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem Keep the last two non empty lines. Written as a subroutine because a
rem value assigned inside a parenthesised block cannot be read back in it.
:Push
set "_P1=%_P2%"
set "_P2=%~1"
exit /b 0

rem ---------------------------------------------------------------- target
rem Ask which folder to work on. A bare Enter keeps the current directory,
rem so the old behaviour is still one keypress away. The answer is turned
rem into an absolute path here, once: both pages print it and dir reads it,
rem and a relative path can mean something else by the time the next action
rem runs. Nothing is stored between the two entries - each asks on its own,
rem because they are usually looking at different folders.
rem usage: call :AskDir   -> IT_FS_DIR set; errorlevel 1 = not a folder
:AskDir
set "IT_FS_DIR="
echo.
<nul set /p "=%L_FS_ASK% "
set /p "IT_FS_DIR="
if not defined IT_FS_DIR set "IT_FS_DIR=%CD%"
rem Quotes off before anything else: Explorer's "Copy as path" and a
rem drag-and-drop paste both hand over a quoted path, and the quotes would
rem otherwise travel into dir and into the existence test. This is the one
rem spot where a path passes through delayed expansion, so a folder whose
rem name contains ! cannot be addressed - the same limit module commands
rem already have.
set "IT_FS_DIR=!IT_FS_DIR:"=!"
if not defined IT_FS_DIR set "IT_FS_DIR=%CD%"
rem Then absolute, without touching the disk: for %%~f resolves a relative
rem path against the current directory, and any later cd would change what
rem that relative path meant. A bare Enter lands here as the current folder.
for %%a in ("!IT_FS_DIR!") do set "IT_FS_DIR=%%~fa"
if not exist "!IT_FS_DIR!\" (
    echo.
    echo   %C_ERR%%L_FS_NODIR%%C_RST%
    exit /b 1
)
exit /b 0

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_3N%"
call "%IT_LIB%\core.bat" :NotReady
goto :Main

rem ---------------------------------------------------------------- display
rem Both items only ever turn a switch ON. The menu reads "show ...", so the
rem action is a set, not a flip: whatever the value was, it ends up in the
rem shown position. That makes it idempotent - a teacher walking down 40
rem machines can press the same key on every one without having to remember
rem which machine was already configured, and there is no state to read
rem before writing.
rem   HideFileExt  0 = shown   (1 = hidden)
rem   Hidden       1 = shown   (2 = hidden)
:ACT_4
set "FS_VAL=HideFileExt"
set "FS_ON=0"
set "FS_HEAD=%L_FS_4N%"
set "_MSG=%L_FS_EX_SHOWN%"
goto :Show

:ACT_5
set "FS_VAL=Hidden"
set "FS_ON=1"
set "FS_HEAD=%L_FS_5N%"
set "_MSG=%L_FS_HD_SHOWN%"
goto :Show

:Show
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %FS_HEAD%"
echo.
call reg add "%IT_ADV%" /v "%FS_VAL%" /t REG_DWORD /d %FS_ON% /f >nul 2>&1

rem Read back instead of trusting the exit code of reg: a policy lock can
rem let the write succeed and the value still snap back. This is the only
rem read on the page and it happens after the write, so "already shown"
rem needs no branch of its own.
set "_RAW="
for /f "tokens=3" %%a in ('call reg query "%IT_ADV%" /v "%FS_VAL%" 2^>nul ^| findstr /i /c:"%FS_VAL%"') do set "_RAW=%%a"
if /i not "%_RAW%"=="0x%FS_ON%" goto :ShowFail
echo   %C_OK%%_MSG%%C_RST%
goto :Refresh

:ShowFail
echo   %C_ERR%%L_FS_WFAIL%%C_RST%
goto :ShowEnd

:Refresh
rem Restarting the shell is the one destructive step on this page, so the
rem decision order matters:
rem   IT_FS_RESTART=Y      explicit yes, used by the test harness
rem   IT_FS_RESTART=N      explicit no
rem   IT_FS_ANSWER set     unattended run: never restart on its own
rem   otherwise            ask, defaulting to no
rem Asking under a scripted run would be pointless anyway - with stdin
rem closed choice cannot read a key and a failure must never count as yes.
if /i "%IT_FS_RESTART%"=="Y" goto :Restart
if /i "%IT_FS_RESTART%"=="N" goto :ShowEnd
if defined IT_FS_ANSWER goto :ShowEnd
call :AskYN "%L_FS_RF_ASK%"
if errorlevel 1 goto :ShowEnd

:Restart
echo.
if exist "%SystemRoot%\System32\taskkill.exe" (
    call taskkill /f /im explorer.exe >nul 2>&1
) else (
    call tskill explorer >nul 2>&1
)
rem Most systems restart the shell by themselves, so wait first and only
rem launch it when nothing came back. Launching unconditionally would pop
rem an extra folder window on the machines that did restart on their own.
call :WaitShell 20
if "%_SH%"=="1" goto :ShellUp
start "" explorer.exe
call :WaitShell 20
:ShellUp
if "%_SH%"=="1" echo   %C_OK%%L_FS_RF_OK%%C_RST%
if not "%_SH%"=="1" echo   %C_WARN%%L_FS_RF_NO%%C_RST%
goto :ShowEnd

:ShowEnd
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ---------------------------------------------------------------- helpers
rem Poll for the shell: explorer needs a moment to register again after
rem being killed, and reporting success too early would be a lie.
rem usage: call :WaitShell 20   -> sets _SH=1 when it is running
:WaitShell
set "_SH=0"
for /l %%i in (1,1,%~1) do call :ShellTick
exit /b 0

:ShellTick
if "%_SH%"=="1" exit /b 0
call tasklist /fi "imagename eq explorer.exe" 2>nul | findstr /i /c:"explorer.exe" >nul 2>&1
if not errorlevel 1 set "_SH=1"
exit /b 0

rem Yes/no question, 0 = yes, 1 = no.
rem IT_FS_ANSWER=Y / N answers the restart question without a prompt, used
rem by the regression run. It only covers the restart: the registry write
rem itself is never skipped, because a scripted run that changes nothing
rem could not tell a broken write from a quiet one.
:AskYN
if defined IT_FS_ANSWER if /i "%IT_FS_ANSWER%"=="Y" exit /b 0
if defined IT_FS_ANSWER exit /b 1
echo.
if "%IT_NT5%"=="1" (
    choice /c NY /n /t:N,15 /m "  %~1 %L_ASK_YN%: "
) else (
    choice /c NY /n /t 15 /d N /m "  %~1 %L_ASK_YN%: "
)
rem 255 = choice itself failed (stdin closed, no console). A plain
rem "errorlevel 2" test is also true for it, which would silently turn a
rem failed read into a YES - the one answer a destructive action must
rem never guess.
if errorlevel 255 exit /b 1
if errorlevel 2 exit /b 0
exit /b 1
