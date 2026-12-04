@echo off
rem ================================================================
rem  modules\network.bat - network tools section
rem  Module contract: see the header of modules\system.bat.
rem
rem  Parsing note: only ASCII markers are used, so nothing depends on the
rem  system language. The IPv4
rem  lines are found by the literal "IPv4" that ipconfig prints in every
rem  language, and the default gateway is taken from the "0.0.0.0 0.0.0.0"
rem  row of route print, which is also language independent.
rem ================================================================

set "IT_MENU_TITLE=%L_NW_TITLE%"
set "IT_MENU_HINT=%L_NW_HINT%"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_NW_1N%"
set "IT_MENU_1_DESC=%L_NW_1D%"
set "IT_MENU_2_NAME=%L_NW_2N%"
set "IT_MENU_2_DESC=%L_NW_2D%"
set "IT_MENU_3_NAME=%L_NW_3N%"
set "IT_MENU_3_DESC=%L_NW_3D%"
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
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_1N%"
echo.
echo   %C_NAME%%L_NW_IP4%%C_RST%
echo.
for /f "tokens=*" %%l in ('ipconfig ^| findstr /c:"IPv4"') do echo   %%l
echo.
echo   %C_NAME%%L_NW_GW%%C_RST%
echo.
call :Gateway
echo.
echo   %C_NAME%%L_NW_MAC%%C_RST%
echo.
getmac /nh /fo table
echo.
echo   %C_DESC%%L_NW_NOTE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ------------------------------------------------------------ gateway
rem The default route row of route print is always
rem    0.0.0.0  0.0.0.0  <gateway>  <iface>  <metric>
rem which is pure ASCII and identical on every language.
:Gateway
set "_GW=0"
for /f "tokens=1,2,3" %%a in ('route print 2^>nul') do if "%%a"=="0.0.0.0" if "%%b"=="0.0.0.0" call :GatewayHit "%%c"
if "%_GW%"=="0" echo   %L_NA%
exit /b 0

:GatewayHit
echo   %~1
set "_GW=1"
exit /b 0

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_2N%"
echo.
echo   %C_DESC%%L_NW_HOSTT%%C_RST%
echo.
set "HOST="
set /p "HOST=  %L_NW_HOST%"
if not defined HOST goto :Main
echo.
ping -n 4 %HOST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ------------------------------------------------------------ port probe
rem A raw TCP connect is the only honest test: ping says nothing about a
rem service, and an open port is what actually matters when a class cannot
rem reach the file server. cmd has no socket, so PowerShell does the work.
rem That is a real dependency, so the page says so instead of pretending:
rem XP has no PowerShell, and the option is documented as such.
rem
rem The answer is written to a temp file and read back, the same way
rem env.bat probes: the command carries quotes, braces and $ signs, which
rem are painful to nest inside for /f.
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_3N%"
echo.
echo   %C_DESC%%L_NW_PORTNOTE%%C_RST%
echo.
rem Prepared values skip the prompts. Only the regression runs use them:
rem the entry script runs chcp through for /f, which consumes a redirected
rem stdin, so answers cannot be fed through "tool < answers.txt".
set "NW_HOST=%IT_NW_HOSTIN%"
if defined NW_HOST goto :ACT_3_HaveHost
set /p "NW_HOST=  %L_NW_HOST%"
if not defined NW_HOST goto :Main
:ACT_3_HaveHost
set "NW_PORT=%IT_NW_PORTIN%"
if defined NW_PORT goto :ACT_3_HavePort
set /p "NW_PORT=  %L_NW_PORT%"
if not defined NW_PORT goto :Main
:ACT_3_HavePort

rem Both answers are checked through a temp file instead of "echo %VAR% |
rem findstr": a name containing & would be split into a second command
rem before findstr ever saw it, and the second half would run. Writing the
rem value with "<nul set /p" keeps it inside quotes, so cmd parses nothing.
rem
rem The check itself uses for /f rather than findstr, because set /p writes
rem no trailing newline and findstr's "$" never matches such a last line.
rem The delimiter set is the allowed alphabet: a line made only of allowed
rem characters yields no token, any other line yields at least one.
set "NW_TMP=%TEMP%\itb_probe_in.txt"
if not defined TEMP set "NW_TMP=%SystemRoot%\Temp\itb_probe_in.txt"
<nul set /p "=!NW_HOST!" > "%NW_TMP%"
set "NW_BAD="
for /f "usebackq delims=0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz._-" %%a in ("%NW_TMP%") do set "NW_BAD=1"
if defined NW_BAD goto :ACT_3_Bad

rem Port: digits only. Leading zeros are stripped before the numeric test,
rem because set /a reads 010 as octal and would turn it into 8.
set "NW_PT=%NW_PORT%"
:ACT_3_Trim
if not defined NW_PT goto :ACT_3_Bad
if not "!NW_PT:~0,1!"=="0" goto :ACT_3_Range
set "NW_PT=!NW_PT:~1!"
goto :ACT_3_Trim
:ACT_3_Range
<nul set /p "=!NW_PT!" > "%NW_TMP%"
set "NW_BAD="
for /f "usebackq delims=0123456789" %%a in ("%NW_TMP%") do set "NW_BAD=1"
if defined NW_BAD goto :ACT_3_Bad
del /f /q "%NW_TMP%" >nul 2>&1
set /a NW_PNUM=!NW_PT!+0
if !NW_PNUM! lss 1 goto :ACT_3_Bad
if !NW_PNUM! gtr 65535 goto :ACT_3_Bad

rem Cheap probe only - no child process unless PowerShell is really there.
if not defined IT_ENV_PS call "%IT_LIB%\env.bat" :Init
if not "%IT_ENV_PS%"=="1" goto :ACT_3_NoPS

echo.
echo   %C_DESC%%L_NW_PROBING%%C_RST%
set "NW_PF=%TEMP%\itb_port.txt"
if not defined TEMP set "NW_PF=%SystemRoot%\Temp\itb_port.txt"
if exist "%NW_PF%" del /f /q "%NW_PF%" >nul 2>&1

rem The host and the port reach PowerShell as environment variables, never
rem as text inside the command line: whatever the user typed is then just
rem a string to .NET, with no chance of ending the quoting or adding an
rem argument. Neither value is validated by the shell any more - the filter
rem above only keeps obviously wrong answers away from the socket layer.
set "IT_NW_PROBE_H=!NW_HOST!"
set "IT_NW_PROBE_P=!NW_PNUM!"
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -Command "$o='ERROR'; $h=$env:IT_NW_PROBE_H; $p=[int]$env:IT_NW_PROBE_P; $c=$null; try { $c=New-Object Net.Sockets.TcpClient; $r=$c.BeginConnect($h,$p,$null,$null); if($r.AsyncWaitHandle.WaitOne(1500,$false)){ try { $c.EndConnect($r); $o='OPEN' } catch { if($_.Exception.InnerException.SocketErrorCode -eq 'HostNotFound'){ $o='ERROR' } else { $o='CLOSED' } } } else { $o='TIMEOUT' } } catch { $o='ERROR' }; if($c -ne $null){ $c.Close() }; Write-Output ('ITPORT ' + $o)" > "%NW_PF%" 2>nul

set "NW_RES="
if exist "%NW_PF%" for /f "tokens=2" %%a in ('type "%NW_PF%" ^| findstr /b /c:"ITPORT"') do set "NW_RES=%%a"
if exist "%NW_PF%" del /f /q "%NW_PF%" >nul 2>&1

echo.
echo   %L_NW_TARGET%	%NW_HOST%:%NW_PNUM%
echo.
if /i "%NW_RES%"=="OPEN" echo   %C_OK%%L_NW_OPEN%%C_RST%
if /i "%NW_RES%"=="CLOSED" echo   %C_WARN%%L_NW_CLOSED%%C_RST%
if /i "%NW_RES%"=="TIMEOUT" echo   %C_WARN%%L_NW_TIMEOUT%%C_RST%
if /i "%NW_RES%"=="ERROR" echo   %C_ERR%%L_NW_PFAIL%%C_RST%
if not defined NW_RES echo   %C_ERR%%L_NW_PFAIL%%C_RST%
goto :ACT_3_End

:ACT_3_Bad
if exist "%NW_TMP%" del /f /q "%NW_TMP%" >nul 2>&1
echo.
echo   %C_ERR%%L_NW_BAD%%C_RST%
goto :ACT_3_End

:ACT_3_NoPS
echo.
echo   %C_ERR%%L_NW_NPS%%C_RST%

:ACT_3_End
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main
