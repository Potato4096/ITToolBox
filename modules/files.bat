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
rem A prepared value skips the prompt. Only the regression runs use it: the
rem entry script runs chcp through for /f, which consumes a redirected
rem stdin, so "tool < answers.txt" cannot reach this prompt at all.
set "IT_FS_DIR=%IT_FS_DIRIN%"
if defined IT_FS_DIR goto :AskDir_Check
echo.
<nul set /p "=%L_FS_ASK% "
set /p "IT_FS_DIR="
:AskDir_Check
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

rem ------------------------------------------------------- batch rename
rem Replaces a literal piece of text inside the name part of every file in
rem the folder. The extension is deliberately left alone: renaming "new
rem text document" to "homework" must not turn .txt into something else.
rem One level only - dir /b /a-d without /s - because a recursive rename
rem is far too easy to fire by accident in a classroom.
rem
rem The same helper walks the folder twice. The first pass is a dry run that
rem only counts and prints; nothing is touched until an explicit yes, and
rem the second pass repeats the exact same mapping. Conflicts (the target
rem name is already there) are counted as skipped in both passes and never
rem overwrite anything.
rem
rem Limit: the text being replaced travels through delayed expansion, so a
rem name containing ! or a pattern containing ! / " cannot be handled. The
rem same limit already applies to folder names in :AskDir.
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_3N%"
call :AskDir
if not errorlevel 1 goto :ACT_3_Ask
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3_Ask
echo.
echo   %C_DESC%%L_FS_RN_NOTE%%C_RST%
echo.
rem The two texts come from IT_RN_OLDIN / IT_RN_NEWIN when set, for the
rem same reason as the folder above: a redirected stdin is unusable here.
set "RN_OLD=%IT_RN_OLDIN%"
if defined RN_OLD goto :ACT_3_HaveOld
<nul set /p "=%L_FS_RN_OLD%: "
set /p "RN_OLD="
if not defined RN_OLD goto :ACT_3_Empty
:ACT_3_HaveOld
set "RN_NEW=%IT_RN_NEWIN%"
if defined IT_RN_NEWIN goto :ACT_3_HaveNew
<nul set /p "=%L_FS_RN_NEW%: "
set "RN_NEW="
set /p "RN_NEW="
:ACT_3_HaveNew

set "RN_HIT=0"
set "RN_SKIP=0"
set "RN_FAIL=0"
set "RN_LINES=0"
set "RN_MORE="
set "RN_EXEC="
echo.
for /f "delims=" %%f in ('dir /b /a-d "!IT_FS_DIR!" 2^>nul') do call :RN_One "%%f"
if "%RN_HIT%"=="0" goto :ACT_3_None

echo.
echo   %L_FS_RN_COUNT%	%RN_HIT%
if not "%RN_SKIP%"=="0" echo   %L_FS_RN_SKIP%	%RN_SKIP%
echo.
call :AskYN "%L_FS_RN_ASK%"
if errorlevel 1 goto :ACT_3_End

rem Second pass: same mapping, now actually renaming. Counters restart so
rem the numbers printed below describe what happened, not what was planned.
set "RN_HIT=0"
set "RN_SKIP=0"
set "RN_FAIL=0"
set "RN_LINES=0"
set "RN_MORE="
set "RN_EXEC=1"
for /f "delims=" %%f in ('dir /b /a-d "!IT_FS_DIR!" 2^>nul') do call :RN_One "%%f"
echo.
echo   %L_FS_RN_DONE%	%RN_HIT%
if not "%RN_FAIL%"=="0" echo   %L_FS_RN_FAIL%	%RN_FAIL%
if not "%RN_SKIP%"=="0" echo   %L_FS_RN_SKIP%	%RN_SKIP%
goto :ACT_3_End

:ACT_3_Empty
echo.
echo   %C_ERR%%L_FS_RN_EMPTY%%C_RST%
goto :ACT_3_End

:ACT_3_None
echo.
echo   %C_WARN%%L_FS_RN_NONE%%C_RST%

:ACT_3_End
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem One file: map the name, count it, and either show or perform the move.
rem %~n1 / %~x1 split the name from the extension without touching the
rem disk, so the replacement can never leak into the suffix.
rem usage: call :RN_One "file name.ext"
:RN_One
set "OF=%~1"
set "BN=%~n1"
set "EX=%~x1"
rem No hit: the text is not in the name part.
if "!BN:%RN_OLD%=!"=="!BN!" exit /b 0
set "NN=!BN:%RN_OLD%=%RN_NEW%!"
rem The replacement produced the same name (empty new text over a text
rem that is not there is already covered above); nothing to do.
if /i "!NN!"=="!BN!" exit /b 0
rem Never overwrite: an existing target is skipped and reported.
if exist "!IT_FS_DIR!\!NN!%EX%" (
    set /a RN_SKIP+=1
    exit /b 0
)
if defined RN_EXEC (
    ren "!IT_FS_DIR!\!OF!" "!NN!%EX%" >nul 2>&1
    if errorlevel 1 (
        set /a RN_FAIL+=1
    ) else (
        set /a RN_HIT+=1
    )
    exit /b 0
)
set /a RN_HIT+=1
rem The preview stops after 20 lines; a folder with 300 files must not
rem scroll the count and the question off the screen. Both the limit test
rem and the echo stay outside a parenthesised block: a name such as
rem "notes (2).txt" carries a closing bracket that would end the block
rem early and turn the rest of the line into a syntax error.
if !RN_LINES! geq 20 goto :RN_More
echo   !OF!  -^>  !NN!%EX%
set /a RN_LINES+=1
exit /b 0

:RN_More
if not defined RN_MORE (
    set "RN_MORE=1"
    echo   %C_DESC%%L_FS_RN_MORE%%C_RST%
)
exit /b 0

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
