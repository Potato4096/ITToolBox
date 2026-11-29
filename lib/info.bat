@echo off
rem ================================================================
rem  info.bat - system and hardware information collection
rem  Interface: call info.bat :Os | :Account | :Cpu | :Memory | :Disk
rem             | :Gpu | :Overview
rem  Job: fetch values and lay them out. No menus, no interaction.
rem
rem  Why not wmic:
rem    Microsoft removed wmic from Windows 11 24H2, and some trimmed Win7
rem    images never had it. Building on it would break the toolbox on new
rem    machines. Only three things exist from XP to 11, so only those are
rem    used: registry (reg query), environment variables, and systeminfo
rem    (slow, called once and cached).
rem
rem  Parsing strategy (important):
rem    The runtime code page is 65001, and findstr cannot match non-ASCII
rem    patterns under it (measured). So there is no "Chinese keyword +
rem    findstr" anywhere. Two language neutral tricks replace it:
rem      a) systeminfo is read by label equality: split each line at the
rem         colon, compare the label with the candidate list in
rem         data\os-labels.txt using if. if compares Unicode, unaffected by
rem         the code page.
rem      b) free disk space is taken from the last line of dir output; its
rem         third field is the byte count in both Chinese and English.
rem
rem  Structure: sections are dispatched with goto, helpers live at the end.
rem    A block never reads a variable it just set (it would expand too
rem    early), so anything needing "set then test" is a subroutine, which
rem    keeps every command on its own line.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Os"       goto :Os
if /i "%~1"==":Account"  goto :Account
if /i "%~1"==":Cpu"      goto :Cpu
if /i "%~1"==":Memory"   goto :Memory
if /i "%~1"==":Disk"     goto :Disk
if /i "%~1"==":Gpu"      goto :Gpu
if /i "%~1"==":Overview" goto :Overview
exit /b 0

rem ================================================================
rem  operating system
rem ================================================================
:Os
if not defined L_NA set "L_NA=NA"
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" ProductName _PNAME
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" DisplayVersion _PVER
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" RegisteredOwner _OWNER
call :EnsureSysinfo
call :SysVal "_INST" IT_LBL_INSTALL
call :SysVal "_BOOT" IT_LBL_BOOT
call :ArchName

echo.
echo   %C_NAME%%L_I_OS_T%%C_RST%
echo.
echo   %L_I_PRODUCT%	%_PNAME%
if /i not "%_PVER%"=="%L_NA%" echo   %L_I_FEATURE%	%_PVER%
echo   %L_I_KERNEL%	%IT_OS_VER%    Windows %IT_OS_NAME%
echo   %L_I_BUILD%	%IT_OS_BUILD%
echo   %L_I_TYPE%	%_ARCH%
echo   %L_I_WINDIR%	%SystemRoot%
echo   %L_I_OWNER%	%_OWNER%
echo.
echo   %C_NAME%%L_I_RUN_T%%C_RST%
echo.
echo   %L_I_INSTALL%	%_INST%
echo   %L_I_BOOT%	%_BOOT%
echo.
echo   %C_DESC%%L_I_OSNOTE1%%C_RST%
echo   %C_DESC%%L_I_OSNOTE2%%C_RST%
exit /b 0

rem ================================================================
rem  computer and account
rem ================================================================
:Account
if not defined L_NA set "L_NA=NA"
if not defined IT_ADMIN call "%~dp0elevate.bat" :Check

echo.
echo   %C_NAME%%L_I_ACC_T%%C_RST%
echo.
echo   %L_I_NAME%	%COMPUTERNAME%
echo   %L_I_USER%	%USERDOMAIN%\%USERNAME%
echo   %L_I_PROFILE%	%USERPROFILE%
echo   %L_I_TEMP%	%TEMP%
echo   %L_I_DOMAIN%	%USERDOMAIN%
echo.
echo   %C_NAME%%L_I_PERM_T%%C_RST%
echo.
if "%IT_ADMIN%"=="1" (
    echo   %L_I_PERM_LV%	%C_OK%%L_ADMIN%%C_RST%
    echo   %L_I_PERM_ACT%	%L_I_ACT_ADMIN%
) else (
    echo   %L_I_PERM_LV%	%C_WARN%%L_USER%%C_RST%
    echo   %L_I_PERM_ACT%	%L_I_ACT_USER%
)
echo.
echo   %C_DESC%%L_I_ACC_NOTE%%C_RST%
exit /b 0

rem ================================================================
rem  processor
rem ================================================================
:Cpu
if not defined L_NA set "L_NA=NA"
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" ProcessorNameString _CPU
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" Identifier _CPUID
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" "~MHz" _MHZ
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" VendorIdentifier _VENDOR
call :ArchName

rem The clock is a REG_DWORD, so reg query prints it as 0xbb8. Hexadecimal
rem means nothing to a teacher, convert it to decimal first.
set "_MHZD=%_MHZ%"
if /i "%_MHZ:~0,2%"=="0x" set /a "_MHZD=%_MHZ%"

echo.
echo   %C_NAME%%L_I_CPU_T%%C_RST%
echo.
echo   %L_I_MODEL%	%_CPU%
echo   %L_I_VENDOR%	%_VENDOR%
echo   %L_I_CPUID%	%_CPUID%
echo   %L_I_LP%	%NUMBER_OF_PROCESSORS%%L_I_UNIT%
if /i not "%_MHZ%"=="%L_NA%" echo   %L_I_MHZ%	%_MHZD% MHz
echo   %L_I_ARCH%	%_ARCH%
echo.
echo   %C_DESC%%L_I_CPU_NOTE%%C_RST%
exit /b 0

rem ================================================================
rem  memory
rem ================================================================
:Memory
if not defined L_NA set "L_NA=NA"
call :EnsureSysinfo
call :SysVal "_MEMT" IT_LBL_MEM_TOTAL
call :SysVal "_MEMF" IT_LBL_MEM_FREE

echo.
echo   %C_NAME%%L_I_MEM_T%%C_RST%
echo.
echo   %L_I_MEM_TOTAL%	%_MEMT%
echo   %L_I_MEM_FREE%	%_MEMF%
echo.
echo   %C_DESC%%L_I_MEM_NOTE1%%C_RST%
echo   %C_DESC%%L_I_MEM_NOTE2%%C_RST%
exit /b 0

rem ================================================================
rem  disks
rem ================================================================
:Disk
if not defined L_NA set "L_NA=NA"
echo.
echo   %C_NAME%%L_I_DISK_T%%C_RST%
echo.
set "_FOUND=0"
for %%d in (C D E F G H I J) do if exist %%d:\ call :DiskOne %%d
if "%_FOUND%"=="0" echo   %L_I_DISK_NONE%
echo.
echo   %C_DESC%%L_I_DISK_NOTE%%C_RST%
exit /b 0

rem ================================================================
rem  display adapters
rem ================================================================
:Gpu
if not defined L_NA set "L_NA=NA"
echo.
echo   %C_NAME%%L_I_GPU_T%%C_RST%
echo.
set "_GN=0"
for %%i in (0000 0001 0002 0003 0004) do call :GpuOne %%i
if "%_GN%"=="0" echo   %L_I_GPU_NONE%
echo.
echo   %C_DESC%%L_I_GPU_NOTE%%C_RST%
exit /b 0

rem ================================================================
rem  machine overview
rem ================================================================
:Overview
if not defined L_NA set "L_NA=NA"
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" ProductName _PNAME
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" ProcessorNameString _CPU
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0000" DriverDesc _GPU
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemManufacturer _MAKER
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemProductName _MODEL
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemSerialNumber _SN
call :EnsureSysinfo
call :SysVal "_MEMT" IT_LBL_MEM_TOTAL
call :ArchName

echo.
echo   %C_NAME%%L_I_OV_ID_T%%C_RST%
echo.
echo   %L_I_NAME%	%COMPUTERNAME%
echo   %L_I_USER%	%USERDOMAIN%\%USERNAME%
if /i not "%_MAKER%"=="%L_NA%" echo   %L_I_MAKER%	%_MAKER%
if /i not "%_MODEL%"=="%L_NA%" echo   %L_I_MODEL%	%_MODEL%
if /i not "%_SN%"=="%L_NA%" echo   %L_I_SN%	%_SN%
echo.
echo   %C_NAME%%L_I_OV_SYS_T%%C_RST%
echo.
echo   %L_I_PRODUCT%	%_PNAME%
echo   %L_I_KERNEL%	%IT_OS_VER%    Windows %IT_OS_NAME%
echo   %L_I_ARCH%	%_ARCH%
echo.
echo   %C_NAME%%L_I_OV_CFG_T%%C_RST%
echo.
echo   %L_I_CPU_T%	%_CPU%
echo   %L_I_LP%	%NUMBER_OF_PROCESSORS%%L_I_UNIT%
echo   %L_I_MEM_T%	%_MEMT%
if /i not "%_GPU%"=="%L_NA%" echo   %L_I_GPU_T%	%_GPU%
echo.
echo   %C_DESC%%L_I_OV_NOTE%%C_RST%
exit /b 0

rem ================================================================
rem  helper: read one registry value
rem  usage: call :RegGet "key path" value name result-var
rem  Missing values come back as L_NA so callers never test for empty.
rem ================================================================
:RegGet
set "_RGV=%L_NA%"
for /f "tokens=2*" %%a in ('reg query "%~1" /v "%~2" 2^>nul ^| findstr /i /c:"%~2"') do set "_RGV=%%b"
set "%~3=%_RGV%"
exit /b 0

rem ================================================================
rem  helper: pull one value out of the cached systeminfo output
rem  usage: call :SysVal result-var label-set-var
rem  The label set is a "|" separated candidate list loaded from
rem  data\os-labels.txt, so the OS language does not have to match the
rem  interface language.
rem ================================================================
:SysVal
set "%~1=%L_NA%"
if not defined IT_SI exit /b 0
if not defined %~2 exit /b 0
for /f "usebackq tokens=1,* delims=:" %%a in ("%IT_SI%") do call :SysHit "%~1" "%%a" "%%b" "%~2"
exit /b 0

:SysHit
rem %1 result var, %2 label from the file, %3 value, %4 label set name
set "_H=0"
for %%p in ("!%~4:|=" "!") do if /i "%~2"=="%%~p" set "_H=1"
if not "%_H%"=="1" exit /b 0
call :Trim "%~1" "%~3"
exit /b 0

rem Strip the leading padding of a value; a separate routine so the block
rem above never reads a variable it has just written.
:Trim
set "_TV=%~2"
for /f "tokens=* delims= " %%x in ("%_TV%") do set "_TV=%%x"
if "%_TV%"=="" set "_TV=%L_NA%"
set "%~1=%_TV%"
exit /b 0

rem ================================================================
rem  helper: cache the systeminfo output
rem  systeminfo takes 2-4 seconds; one copy is shared by every field in
rem  the same page instead of paying that cost per field.
rem ================================================================
:EnsureSysinfo
if defined IT_SI_READY exit /b 0
call :EnsureLabels
set "IT_SI=%TEMP%\itb_sysinfo.txt"
if exist "%IT_SI%" del /f /q "%IT_SI%" >nul 2>&1
systeminfo > "%IT_SI%" 2>nul
if not exist "%IT_SI%" set "IT_SI="
set "IT_SI_READY=1"
exit /b 0

rem ================================================================
rem  helper: load the systeminfo label table (once per run)
rem ================================================================
:EnsureLabels
if defined IT_LBL_READY exit /b 0
set "IT_LBL_READY=1"
set "_LF=%~dp0..\data\os-labels.txt"
if not exist "%_LF%" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("%_LF%") do set "IT_LBL_%%a=%%b"
exit /b 0

rem ================================================================
rem  helper: turn PROCESSOR_ARCHITECTURE into something readable
rem ================================================================
:ArchName
set "_ARCH=%PROCESSOR_ARCHITECTURE%"
if /i "%_ARCH%"=="x86" set "_ARCH=x86 (%L_I_A32%)"
if /i "%_ARCH%"=="AMD64" set "_ARCH=x64 (%L_I_A64%)"
if /i "%_ARCH%"=="ARM64" set "_ARCH=ARM64 (%L_I_A64%)"
exit /b 0

rem ================================================================
rem  helper: free space of one partition
rem  The last non-empty line of dir /-c looks like
rem      6 Dir(s)   52683796480 bytes free
rem  and the same layout holds on localized systems, only the words change.
rem  Both put the byte count in field 3, so no text has to be matched.
rem  set /a is 32-bit and a 50 GB byte count overflows it, so the decimal
rem  GB figure comes from dropping the last 9 digits as a string.
rem ================================================================
:DiskOne
set "_D=%~1"
set "_LAST="
set "_BYTES="
for /f "usebackq delims=" %%a in (`dir /-c %_D%:\ 2^>nul`) do if not "%%a"=="" set "_LAST=%%a"
set "_FOUND=1"
if not defined _LAST goto :DiskOneFail
for /f "tokens=1,2,3" %%a in ("%_LAST%") do set "_BYTES=%%c"
if not defined _BYTES goto :DiskOneFail
set "_GB=%_BYTES:~0,-9%"
if "%_GB%"=="" set "_GB=0"
echo   %_D%:   %L_I_DISK_AVAIL% %_GB% GB   (%_BYTES% %L_I_DISK_BYTES%)
exit /b 0
:DiskOneFail
echo   %_D%:   %L_I_DISK_UNKNOWN%
exit /b 0

rem ================================================================
rem  helper: print one display adapter
rem ================================================================
:GpuOne
set "_DESC="
set "_DRV="
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\%~1" DriverDesc _DESC
if /i "%_DESC%"=="%L_NA%" exit /b 0
set /a _GN+=1
echo   %_GN%. %_DESC%
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\%~1" DriverVersion _DRV
if /i not "%_DRV%"=="%L_NA%" echo        %L_I_GPU_DRV%	%_DRV%
exit /b 0
