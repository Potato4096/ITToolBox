@echo off
rem ================================================================
rem  modules\files.bat - file tools section
rem  Module contract: see the header of modules\system.bat.
rem
rem  How the totals are read: the last two lines of dir /s /-c are the
rem  summary, the second to last holds the file count and the third field
rem  of the last one is the free space. Field positions are the same on
rem  every language, so nothing has to be keyword matched - which would
rem  fail anyway, because findstr cannot match non ASCII under code page
rem  65001.
rem
rem  Two of the items are Explorer display switches (extensions, hidden
rem  files). They are per user settings under HKCU, so no elevation is
rem  involved, and they are plain DWORD values:
rem      HideFileExt  0 = extensions shown, 1 = hidden
rem      Hidden       1 = hidden items shown, 2 = hidden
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

:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_1N%"
echo.
echo   %L_FS_DIR%	%CD%
echo.
dir /b
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_2N%"
echo.
echo   %L_FS_DIR%	%CD%
echo.
echo   %C_DESC%%L_FS_SCAN%%C_RST%
echo.

rem dir /s prints one summary after each subdirectory, only the last two
rem lines are the whole tree. Dump to a temp file first, then roll the
rem last two non empty lines into _P1 / _P2.
set "DR=%TEMP%\itb_dirsum.txt"
dir /s /-c > "%DR%" 2>nul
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

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %L_FS_3N%"
call "%IT_LIB%\core.bat" :NotReady
goto :Main

rem ---------------------------------------------------------------- toggles
:ACT_4
set "IT_FS_KIND=EXT"
goto :Toggle

:ACT_5
set "IT_FS_KIND=HID"
goto :Toggle

:Toggle
rem One routine for both switches; only the value name and the wording
rem differ, so a third display switch costs six lines here.
if /i "%IT_FS_KIND%"=="EXT" goto :TogExt
set "FS_VAL=Hidden"
set "FS_HEAD=%L_FS_5N%"
goto :TogDisp

:TogExt
set "FS_VAL=HideFileExt"
set "FS_HEAD=%L_FS_4N%"

:TogDisp
call "%IT_LIB%\ui.bat" :Header "%L_FS_TITLE% / %FS_HEAD%"
echo.
call :ReadState
echo   %L_FS_ST%	%_ST%
echo.

rem Pick the direction: whatever the state is now, the action is the
rem opposite of it. An unreadable state is treated as "off" so the user
rem still gets a way to switch it on.
rem _NEW is the raw DWORD to write, and the two switches do not share a
rem numbering: HideFileExt 0 = shown, while Hidden 1 = shown and 2 = off.
if /i "%IT_FS_KIND%"=="EXT" goto :TogDirExt
set "_NEW=1"
set "_ASK=%L_FS_HD_ON%"
if "%_ON%"=="1" set "_NEW=2"
if "%_ON%"=="1" set "_ASK=%L_FS_HD_OFF%"
goto :TogAsk

:TogDirExt
set "_NEW=0"
set "_ASK=%L_FS_EX_ON%"
if "%_ON%"=="1" set "_NEW=1"
if "%_ON%"=="1" set "_ASK=%L_FS_EX_OFF%"

:TogAsk
call :AskYN "%_ASK%"
if errorlevel 1 goto :TogCancel

call reg add "%IT_ADV%" /v "%FS_VAL%" /t REG_DWORD /d %_NEW% /f >nul 2>&1

rem Read back instead of trusting the exit code of reg: a policy lock can
rem let the write succeed and the value still snap back. Compare the raw
rem hex text, because the boolean above is not the stored number.
call :ReadState
echo.
if not "%_GOT%"=="1" goto :TogFail
if /i not "%_RAW%"=="0x%_NEW%" goto :TogFail
rem Show the state as read back, not as intended: if the write half worked
rem the user sees the truth here before the message.
echo   %L_FS_ST%	%_ST%
echo.
echo   %C_OK%%L_FS_WROTE%%C_RST%
goto :TogRefresh

:TogFail
echo   %C_ERR%%L_FS_WFAIL%%C_RST%
goto :TogEnd

:TogRefresh
rem Restarting the shell is the one destructive step on this page, so the
rem decision order matters:
rem   IT_FS_RESTART=Y      explicit yes, used by the test harness
rem   IT_FS_RESTART=N      explicit no
rem   IT_FS_ANSWER set     unattended run: never restart on its own
rem   otherwise            ask, defaulting to no
rem Asking under a scripted run would be pointless anyway - with stdin
rem closed choice cannot read a key and a failure must never count as yes.
if /i "%IT_FS_RESTART%"=="Y" goto :TogRestart
if /i "%IT_FS_RESTART%"=="N" goto :TogEnd
if defined IT_FS_ANSWER goto :TogEnd
call :AskYN "%L_FS_RF_ASK%"
if errorlevel 1 goto :TogEnd

:TogRestart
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
if "%_SH%"=="1" goto :TogShellUp
start "" explorer.exe
call :WaitShell 20
:TogShellUp
if "%_SH%"=="1" echo   %C_OK%%L_FS_RF_OK%%C_RST%
if not "%_SH%"=="1" echo   %C_WARN%%L_FS_RF_NO%%C_RST%
goto :TogEnd

:TogCancel
echo.
echo   %L_CANCELED%

:TogEnd
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ---------------------------------------------------------------- helpers
rem Read one DWORD from the Explorer Advanced key.
rem Sets _GOT=1 when the value was actually read, _ON=1 when the switch is
rem in its "on" position, _ST to the text shown on the page.
:ReadState
set "_V="
set "_RAW="
set "_GOT=0"
set "_ON=0"
set "_ST=%L_NA%"
for /f "tokens=3" %%a in ('call reg query "%IT_ADV%" /v "%FS_VAL%" 2^>nul ^| findstr /i /c:"%FS_VAL%"') do set "_V=%%a"
if not defined _V exit /b 0
set "_GOT=1"
set "_RAW=%_V%"
if /i "%IT_FS_KIND%"=="EXT" goto :ReadExt
if "%_V%"=="0x1" set "_ON=1"
goto :ReadText
:ReadExt
if "%_V%"=="0x0" set "_ON=1"
:ReadText
if "%_ON%"=="1" set "_ST=%L_FS_ST_ON%"
if "%_ON%"=="0" set "_ST=%L_FS_ST_OFF%"
exit /b 0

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
rem IT_FS_ANSWER=Y / N skips the prompt, used by the regression run so it
rem never touches the registry or the shell. IT_FS_ANSWER=N also skips the
rem write itself, so the whole page stays read only.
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
