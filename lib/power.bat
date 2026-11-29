@echo off
rem ================================================================
rem  power.bat - power capabilities, sleep and hibernate
rem
rem  Interface:
rem    call power.bat :Status      print a capability summary
rem    call power.bat :Sleep       suspend (returns after wake)
rem    call power.bat :Hibernate   hibernate
rem
rem  Compatibility (XP to 11):
rem    1) Capabilities: powercfg /a exists from Vista on. On XP the power
rem       schemes are listed instead, and the limitation is spelled out.
rem    2) Shutdown / restart / sign out: XP only accepts the dash form
rem       (-s -r -l), newer systems the slash form (/s /r /l); modules\
rem       power.bat branches on the version.
rem    3) Hibernate: shutdown /h from Vista on; XP has no such switch and
rem       goes through powrprof's SetSuspendState instead.
rem    4) Sleep: rundll32 powrprof.dll,SetSuspendState is the only command
rem       line route. It has a known side effect: on a machine with hibernate
rem       enabled it may hibernate instead of sleeping. The interface says so.
rem
rem  Sleep availability test (important):
rem    powercfg /a output is localised, and under code page 65001 findstr
rem    cannot match non-ASCII patterns (measured), so no words like
rem    "Standby" are matched here. The structure is used instead: section
rem    headers start at column 0, state entries are indented, and the first
rem    section is the "available" one. Any ASCII state code in it - (S0,
rem    (S1), (S2), (S3) - means standby is supported.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Status"    goto :Status
if /i "%~1"==":Sleep"     goto :Sleep
if /i "%~1"==":Hibernate" goto :Hibernate
exit /b 0

rem ================================================================
rem  capability summary
rem ================================================================
:Status
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :Firmware

echo.
echo   %L_PW_ST_FW%	%IT_FW%
if /i "%IT_FW%"=="UEFI" (
    echo                   %L_PW_ST_UEFI%
) else (
    echo                   %L_PW_ST_LEGACY%
)
echo.

if "%IT_NT5%"=="1" goto :StatusXP

rem Vista and later: let the system speak for itself, it beats guessing
echo   %C_DESC%%L_PW_ST_AVAIL%%C_RST%
echo.
powercfg /a
echo.
echo   %C_DESC%%L_PW_ST_NOTE1%%C_RST%
echo   %C_DESC%%L_PW_ST_NOTE2%%C_RST%
goto :StatusEnd

:StatusXP
echo   %C_DESC%%L_PW_ST_XP1%%C_RST%
echo   %C_DESC%%L_PW_ST_XP2%%C_RST%
echo.
echo   %C_DESC%%L_PW_ST_SCHEME%%C_RST%
powercfg /query 2>nul | findstr /i /c:"GUID"
goto :StatusEnd

:StatusEnd
echo.
exit /b 0

rem ================================================================
rem  enter sleep
rem  returns 0 = resumed from sleep, 1 = no usable standby, not attempted
rem ================================================================
:Sleep
if not defined IT_NT5 call "%~dp0os.bat" :Init

if "%IT_NT5%"=="1" goto :SleepDo
call :SleepAvail
if errorlevel 1 exit /b 1

:SleepDo
echo.
echo   %C_DESC%%L_PW_GOING_SLEEP%%C_RST%
ping -n 2 127.0.0.1 >nul 2>&1
rundll32.exe powrprof.dll,SetSuspendState 0,1,0
exit /b 0

rem ================================================================
rem  enter hibernate
rem  returns 0 = requested, 1 = failed (usually hibernate is disabled)
rem ================================================================
:Hibernate
if not defined IT_NT5 call "%~dp0os.bat" :Init

if "%IT_NT5%"=="1" goto :HibXP
shutdown /h >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:HibXP
rem XP has no shutdown /h, only powrprof. Passing arguments through rundll32
rem is unreliable, but this branch wants hibernate anyway, which is exactly
rem what it does, so it is acceptable.
echo.
echo   %C_DESC%%L_PW_GOING_HIB%%C_RST%
ping -n 2 127.0.0.1 >nul 2>&1
rundll32.exe powrprof.dll,SetSuspendState 1,1,0
exit /b 0

rem ================================================================
rem  helper: does this machine really support standby
rem  No text is matched: headers start at column 0, entries are indented,
rem  the first section is the available one, and an ASCII state code in it
rem  means standby works.
rem  returns 0 = supported, 1 = not supported
rem ================================================================
:SleepAvail
if not defined IT_NT5 call "%~dp0os.bat" :Init
if "%IT_NT5%"=="1" exit /b 0

set "_GRP=1"
set "_SEEN=0"
set "_OK=1"
for /f "usebackq delims=" %%l in (`powercfg /a 2^>nul`) do call :ScanLine "%%l"
exit /b %_OK%

:ScanLine
set "_L=%~1"
if "%_L%"=="" exit /b 0

rem A line without leading space is a section header. Once state entries
rem have been seen, a new header means the "not available" section started.
if not "%_L:~0,1%"==" " goto :SL_Header

set "_SEEN=1"
if not "%_GRP%"=="1" exit /b 0
echo %_L% | findstr /c:"(S0" /c:"(S1)" /c:"(S2)" /c:"(S3)" >nul
if not errorlevel 1 set "_OK=0"
exit /b 0

:SL_Header
if "%_SEEN%"=="1" set "_GRP=2"
exit /b 0

rem ================================================================
rem  helper: firmware type
rem  firmware_type only exists from Windows 8 on. Older systems report
rem  "unknown" rather than a guess, so nobody is told to press the wrong key.
rem ================================================================
:Firmware
if not defined L_PW_FW_UNKNOWN set "L_PW_FW_UNKNOWN=unknown"
if not defined IT_FW set "IT_FW=%firmware_type%"
if not defined IT_FW set "IT_FW=%L_PW_FW_UNKNOWN%"
exit /b 0
