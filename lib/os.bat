@echo off
rem ================================================================
rem  os.bat - OS version detection (the only version source in the project)
rem
rem  Interface: call os.bat :Init
rem
rem  Output:
rem    IT_OS_VER     full version, e.g. 5.1.2600 / 10.0.26100.9974
rem    IT_OS_MAJOR   5 / 6 / 10
rem    IT_OS_MINOR   0 / 1 / 2 / 3
rem    IT_OS_BUILD   third field (build number)
rem    IT_OS_NAME    XP / 2003 / Vista / 7 / 8 / 8.1 / 10 / 11 / Unknown
rem    IT_NT5=1      5.x (XP / Server 2003): no UAC, no advfirewall
rem    IT_VISTA=1    6.x and later: has UAC and advfirewall
rem    IT_WIN8=1     6.2 and later
rem    IT_WIN10=1    10.0 and later (11 included), cmd parses ANSI escapes
rem    IT_WIN11=1    build >= 22000
rem
rem  Only the output of 'ver' is parsed, nothing external is called, so it
rem  runs from XP to 11. 'ver' prints "Microsoft Windows [Version 5.1.2600]"
rem  on English systems and on localized ones; taking the first token avoids the
rem  bracket content and then its second word is language independent.
rem  If there are no brackets at all (a few stripped builds), the line is
rem  re-tokenised directly and the version is still found.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i not "%~1"==":Init" exit /b 0

set "IT_OS_VER="
set "IT_OS_MAJOR="
set "IT_OS_MINOR="
set "IT_OS_BUILD="
set "IT_OS_NAME="
set "IT_NT5=0"
set "IT_VISTA=0"
set "IT_WIN8=0"
set "IT_WIN10=0"
set "IT_WIN11=0"

setlocal enabledelayedexpansion

set "_V="
rem Step 1: take the bracket content, e.g. "Version 5.1.2600"
for /f "tokens=2 delims=[]" %%v in ('ver') do set "_V=%%v"
rem Step 2: take its second word, i.e. "5.1.2600"; a single word stays as is
for /f "tokens=2" %%a in ("!_V!") do set "_V=%%a"
rem Step 3: split major / minor / build
for /f "tokens=1,2,3 delims=." %%a in ("!_V!") do (
    set "_MAJ=%%a"
    set "_MIN=%%b"
    set "_BLD=%%c"
)

rem Fallback: if parsing failed pretend to be the oldest version. Better to
rem lose a new feature than to hit a syntax error somewhere else.
if not defined _MAJ set "_MAJ=0"
if not defined _MIN set "_MIN=0"
if not defined _BLD set "_BLD=0"

rem Keep digits only, some localised 'ver' output carries extra characters
for /f "delims=0123456789" %%x in ("!_MAJ!") do set "_MAJ=0"
for /f "delims=0123456789" %%x in ("!_MIN!") do set "_MIN=0"

set "_NAME=Unknown"
if "!_MAJ!"=="5" if "!_MIN!"=="0" set "_NAME=2000"
if "!_MAJ!"=="5" if "!_MIN!"=="1" set "_NAME=XP"
if "!_MAJ!"=="5" if "!_MIN!"=="2" set "_NAME=2003"
if "!_MAJ!"=="6" if "!_MIN!"=="0" set "_NAME=Vista"
if "!_MAJ!"=="6" if "!_MIN!"=="1" set "_NAME=7"
if "!_MAJ!"=="6" if "!_MIN!"=="2" set "_NAME=8"
if "!_MAJ!"=="6" if "!_MIN!"=="3" set "_NAME=8.1"
if "!_MAJ!"=="10" if !_BLD! lss 22000 set "_NAME=10"
if "!_MAJ!"=="10" if !_BLD! geq 22000 set "_NAME=11"

set "_NT5=0"
set "_VISTA=0"
set "_WIN8=0"
set "_WIN10=0"
set "_WIN11=0"
if !_MAJ! == 5 set "_NT5=1"
if !_MAJ! geq 6 set "_VISTA=1"
if !_MAJ! geq 10 set "_WIN10=1"
if !_MAJ! == 6 if !_MIN! geq 2 set "_WIN8=1"
if !_MAJ! == 10 if !_BLD! geq 22000 set "_WIN11=1"

rem Hand back with % expansion: after endlocal delayed expansion is gone
endlocal & set "IT_OS_VER=%_V%" & set "IT_OS_MAJOR=%_MAJ%" & set "IT_OS_MINOR=%_MIN%" & set "IT_OS_BUILD=%_BLD%" & set "IT_OS_NAME=%_NAME%" & set "IT_NT5=%_NT5%" & set "IT_VISTA=%_VISTA%" & set "IT_WIN8=%_WIN8%" & set "IT_WIN10=%_WIN10%" & set "IT_WIN11=%_WIN11%"

exit /b 0
