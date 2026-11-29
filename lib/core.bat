@echo off
rem ================================================================
rem  core.bat - core library
rem  Job: terminal capability probing, colour variables, shared output
rem  Interface:
rem    call core.bat :Init      build the ESC and C_* variables
rem    call core.bat :Cleanup   farewell message on exit
rem    call core.bat :Wait      pause until a key is pressed
rem    call core.bat :Title T   print a small heading
rem    call core.bat :NotReady  print the "not implemented" notice
rem
rem  Colours are published as C_* variables; on a terminal without ANSI
rem  support they are empty, so the interface degrades to plain text
rem  instead of dumping escape sequences. IT_VT_FORCE=0/1 overrides.
rem
rem  No PowerShell. Before Windows 10 the cmd console does not parse ANSI
rem  escapes, so colour is enabled only on Windows 10 build 10586 or later,
rem  or in a terminal known to handle VT (Windows Terminal, ConEmu).
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Init"     goto :Init
if /i "%~1"==":Cleanup"  goto :Cleanup
if /i "%~1"==":Wait"     goto :Wait
if /i "%~1"==":Title"    goto :Title
if /i "%~1"==":NotReady" goto :NotReady
exit /b 0

:Init
rem Version info drives the colour decision; probe again when called
rem standalone (repeating it is harmless).
if not defined IT_WIN10 call "%~dp0os.bat" :Init

set "IT_VT=0"
rem conhost parses ANSI escapes from Windows 10 1511 (build 10586) on
if "%IT_WIN10%"=="1" if %IT_OS_BUILD% geq 10586 set "IT_VT=1"
rem Windows Terminal and ConEmu do their own VT parsing, safe on 7/8.1
if defined WT_SESSION set "IT_VT=1"
if defined ConEmuPID set "IT_VT=1"
rem Manual override wins
if defined IT_VT_FORCE set "IT_VT=%IT_VT_FORCE%"

rem Only generate ESC when it is actually needed: XP cmd does not know
rem $E and would print the two characters literally.
set "ESC="
if "%IT_VT%"=="1" for /f %%a in ('echo prompt $E ^| cmd') do set "ESC=%%a"

set "C_RST="
set "C_TITLE="
set "C_NAME="
set "C_SELN="
set "C_MARK="
set "C_DESC="
set "C_OK="
set "C_WARN="
set "C_ERR="

if "%IT_VT%"=="1" (
    set "C_RST=%ESC%[0m"
    set "C_TITLE=%ESC%[1;36m"
    set "C_NAME=%ESC%[1;37m"
    set "C_SELN=%ESC%[1;36m"
    set "C_MARK=%ESC%[96m"
    set "C_DESC=%ESC%[90m"
    set "C_OK=%ESC%[32m"
    set "C_WARN=%ESC%[33m"
    set "C_ERR=%ESC%[31m"
)
exit /b 0

:Cleanup
echo.
echo   %C_DESC%%L_BYE%%C_RST%
echo.
exit /b 0

:Wait
echo.
echo   %C_DESC%%L_WAIT%%C_RST%
pause >nul
exit /b 0

:Title
echo.
echo   %C_TITLE%%~2%C_RST%
echo   %C_DESC%------------------------------------------------------------%C_RST%
exit /b 0

:NotReady
echo.
echo   %C_WARN%%L_NOTREADY%%C_RST%
call "%~dp0core.bat" :Wait
exit /b 0
