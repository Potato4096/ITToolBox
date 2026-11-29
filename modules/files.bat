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
rem ================================================================

set "IT_MENU_TITLE=%L_FS_TITLE%"
set "IT_MENU_HINT=%L_FS_HINT%"
set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_FS_1N%"
set "IT_MENU_1_DESC=%L_FS_1D%"
set "IT_MENU_2_NAME=%L_FS_2N%"
set "IT_MENU_2_DESC=%L_FS_2D%"
set "IT_MENU_3_NAME=%L_FS_3N%"
set "IT_MENU_3_DESC=%L_FS_3D%"
set "IT_MENU_4_NAME=%L_MAIN%"
set "IT_MENU_4_KEY=B"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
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
