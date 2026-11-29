@echo off
rem ================================================================
rem  lab.bat - classroom maintenance helper (process scanning and listing)
rem
rem  Interface:
rem    call lab.bat :Scan "list file" "output file"
rem        find which classroom management programs from the list are running
rem        output: one PID|image name per line (an empty file when nothing
rem        matches, never a missing file)
rem    call lab.bat :List "output file"
rem        list the first 20 processes
rem        output: index|image name|PID per line
rem
rem  Job: only find out WHICH processes exist. Ending them is up to the
rem       caller, after the user confirmed - so what the user saw is exactly
rem       what gets killed.
rem
rem  Implementation: take a process snapshot with the built-in tasklist, then
rem       match image names from the list with findstr. No PowerShell, and no
rem       wmic (removed from recent Windows), so XP and 11 behave the same.
rem       List file line format: image name|note, lines starting with ; are
rem       comments.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Scan" goto :Scan
if /i "%~1"==":List" goto :List
exit /b 0

rem ================================================================
rem  scan: which of the listed processes are running
rem ================================================================
:Scan
set "_LIST=%~2"
set "_OUT=%~3"
if not defined _OUT set "_OUT=%TEMP%\itb_scan_out.txt"
if exist "%_OUT%" del /f /q "%_OUT%" >nul 2>&1

rem Create an empty file first: callers can open it either way, no need to
rem test whether it exists.
type nul > "%_OUT%"

if not exist "%_LIST%" exit /b 2

call :EnsureTasklist
if not defined IT_TL_OK exit /b 1

rem Build one findstr condition list out of every image name and match the
rem whole snapshot in a single pass instead of rescanning it per name.
set "_PAT="
for /f "usebackq tokens=1 delims=|" %%n in ("%_LIST%") do call :AddPat "%%n"
if not defined _PAT exit /b 0

for /f "tokens=1,2 delims=," %%a in ('findstr /i %_PAT% "%IT_TL%" 2^>nul') do >> "%_OUT%" echo %%~b^|%%~a
exit /b 0

rem ================================================================
rem  list: the first 20 processes, enough to pick a target
rem ================================================================
:List
set "_OUT=%~2"
if not defined _OUT set "_OUT=%TEMP%\itb_plist.txt"
if exist "%_OUT%" del /f /q "%_OUT%" >nul 2>&1
type nul > "%_OUT%"

call :EnsureTasklist
if not defined IT_TL_OK exit /b 1

set "_N=0"
for /f "usebackq tokens=1,2 delims=," %%a in ("%IT_TL%") do call :AddRow "%%~a" "%%~b"
exit /b 0

rem ================================================================
rem  helper: add one image name to the match conditions
rem  Empty lines and ; comments are skipped.
rem ================================================================
:AddPat
set "_L=%~1"
if "%_L%"=="" exit /b 0
if "%_L:~0,1%"==";" exit /b 0
set "_PAT=%_PAT% /c:%_L%"
exit /b 0

rem ================================================================
rem  helper: write one row of the process list, 20 rows at most
rem  Written on its own line to dodge the ">> versus echo" precedence trap.
rem ================================================================
:AddRow
set /a _N+=1
if %_N% gtr 20 exit /b 0
>> "%_OUT%" echo %_N%^|%~1^|%~2
exit /b 0

rem ================================================================
rem  helper: make sure tasklist exists and take a snapshot
rem  tasklist is missing on XP Home; fail instead of guessing at some other
rem  tool's output format.
rem ================================================================
:EnsureTasklist
set "IT_TL_OK="
if defined IT_TL_READY (
    if exist "%IT_TL%" (
        set "IT_TL_OK=1"
        exit /b 0
    )
)

set "IT_TL=%TEMP%\itb_tasklist.txt"
if exist "%IT_TL%" del /f /q "%IT_TL%" >nul 2>&1
tasklist /fo csv /nh > "%IT_TL%" 2>nul
if not exist "%IT_TL%" exit /b 1

rem An empty file, or just a few header bytes, means tasklist did not work
for %%f in ("%IT_TL%") do if %%~zf lss 10 exit /b 1

set "IT_TL_READY=1"
set "IT_TL_OK=1"
exit /b 0
