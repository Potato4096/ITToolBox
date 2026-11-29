@echo off
rem ================================================================
rem  tools\fakereg\reg.cmd - stand-in for reg.exe during testing
rem  Not shipped. The sandbox blocks the real reg.exe, so the Explorer
rem  switch pages cannot be exercised at all without this. Prepend this
rem  folder to PATH and the module's "reg query" / "reg add" calls land
rem  here instead, backed by a plain text state file.
rem
rem  state.txt holds one "name value" pair per line:
rem      HideFileExt 0x1
rem      Hidden 0x2
rem  It is a mutable test artifact and is not tracked by git; :Ensure
rem  recreates it with the Windows defaults whenever it is missing.
rem ================================================================

call :Ensure
if /i "%~1"=="query" goto :Query
if /i "%~1"=="add" goto :Add
exit /b 1

:Ensure
rem A fresh clone has no state file. Seed the defaults instead of failing,
rem so the stub works straight out of the box.
if exist "%~dp0state.txt" exit /b 0
> "%~dp0state.txt" echo HideFileExt 0x1
>> "%~dp0state.txt" echo Hidden 0x2
exit /b 0

:Query
rem usage: reg query <key> /v <name>     -> prints the value line
findstr /i /c:"%~4 " "%~dp0state.txt" >nul 2>&1
if errorlevel 1 exit /b 1
echo.
echo HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced
for /f "usebackq tokens=1,2" %%a in ("%~dp0state.txt") do if /i "%%a"=="%~4" echo     %%a    REG_DWORD    %%b
echo.
exit /b 0

:Add
rem usage: reg add <key> /v <name> /t REG_DWORD /d <data> /f
set "_N=%~4"
set "_D=%~8"
if "%_D%"=="0" set "_D=0x0"
if "%_D%"=="1" set "_D=0x1"
if "%_D%"=="2" set "_D=0x2"
> "%~dp0state.new" type nul
for /f "usebackq tokens=1,2" %%a in ("%~dp0state.txt") do call :Rewrite "%%a" "%%b"
>nul move /y "%~dp0state.new" "%~dp0state.txt"
exit /b 0

:Rewrite
if /i "%~1"=="%_N%"       >> "%~dp0state.new" echo %~1 %_D%
if /i not "%~1"=="%_N%"   >> "%~dp0state.new" echo %~1 %~2
exit /b 0
