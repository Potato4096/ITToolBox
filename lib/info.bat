@echo off
rem ================================================================
rem  info.bat - 系统与硬件信息采集
rem  接口：call info.bat :Os | :Account | :Cpu | :Memory | :Disk | :Gpu | :Overview
rem  职责：只负责"取数据并排版打印"，不做菜单、不做交互。
rem
rem  为什么不用 wmic：
rem    wmic 在 Windows 11 24H2 已被微软从系统里移除，Win7 之前的
rem    部分精简版也没有。把它当主力，工具箱在新机器上会直接失效。
rem    本文件因此只用三样从 XP 到 11 都在的东西：
rem      1) 注册表（reg query）—— 处理器型号、产品名、显卡名、整机序列号
rem      2) 环境变量        —— 计算机名、用户、核心数、架构
rem      3) systeminfo      —— 内存、安装时间、启动时间（慢，按需调用并缓存）
rem
rem  兼容性说明：
rem    注册表路径与值名在 XP 到 11 上完全一致，与系统语言无关。
rem    systeminfo 的标签随语言变化，这里对中英文各写一组关键词，
rem    用 findstr 多条件匹配，取不到时显示"未获取"而不是报错。
rem
rem  结构约定：主流程按 section 用 goto 分发，末尾是子过程。
rem    括号块内不直接读刚赋值的变量（会提前展开），需要"先取后判"的地方
rem    一律拆成 :子过程 处理，保证每条命令都在独立行上解析。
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
rem  系统版本
rem ================================================================
:Os
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" ProductName _PNAME
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" DisplayVersion _PVER
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" RegisteredOwner _OWNER
call :EnsureSysinfo
call :SysValList "_INST" "初始安装日期" "Original Install Date"
call :SysValList "_BOOT" "系统启动时间" "System Boot Time"
call :ArchName

echo.
echo   %C_NAME%操作系统%C_RST%
echo.
echo   产品名称      %_PNAME%
if /i not "%_PVER%"=="未获取" echo   功能更新      %_PVER%
echo   内核版本      %IT_OS_VER%    Windows %IT_OS_NAME%
echo   内部版本      %IT_OS_BUILD%
echo   系统类型      %_ARCH%
echo   系统目录      %SystemRoot%
echo   注册用户      %_OWNER%
echo.
echo   %C_NAME%运行状态%C_RST%
echo.
echo   安装时间      %_INST%
echo   启动时间      %_BOOT%
echo.
echo   %C_DESC%说明：产品名称取自注册表，微软在部分系统上会把新版本仍标成%C_RST%
echo   %C_DESC%"Windows 10"。以"内核版本"一行为准，本工具按主次版本号判定。%C_RST%
exit /b 0

rem ================================================================
rem  计算机与账户
rem ================================================================
:Account
if not defined IT_ADMIN call "%~dp0elevate.bat" :Check

echo.
echo   %C_NAME%计算机%C_RST%
echo.
echo   计算机名      %COMPUTERNAME%
echo   登录用户      %USERDOMAIN%\%USERNAME%
echo   用户目录      %USERPROFILE%
echo   临时目录      %TEMP%
echo   用户域        %USERDOMAIN%
echo.
echo   %C_NAME%权限%C_RST%
echo.
if "%IT_ADMIN%"=="1" (
    echo   权限级别      %C_OK%管理员%C_RST%
    echo   行为          需要管理员的操作原地执行，不再弹窗
) else (
    echo   权限级别      %C_WARN%标准用户%C_RST%
    echo   行为          需要管理员的操作会先申请提权
)
echo.
echo   %C_DESC%本地账户的"用户域"就是计算机名；加入域后这里显示域名。%C_RST%
exit /b 0

rem ================================================================
rem  处理器
rem ================================================================
:Cpu
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" ProcessorNameString _CPU
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" Identifier _CPUID
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" "~MHz" _MHZ
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" VendorIdentifier _VENDOR
call :ArchName

rem 频率在注册表里是 REG_DWORD，reg query 会打成 0xbb8 这种十六进制，
rem 直接显示对师生没有意义，转成十进制再输出
set "_MHZD=%_MHZ%"
if /i "%_MHZ:~0,2%"=="0x" set /a "_MHZD=%_MHZ%"

echo.
echo   %C_NAME%处理器%C_RST%
echo.
echo   型号          %_CPU%
echo   厂商          %_VENDOR%
echo   架构标识      %_CPUID%
echo   逻辑处理器    %NUMBER_OF_PROCESSORS% 个
if /i not "%_MHZ%"=="未获取" echo   标称频率      %_MHZD% MHz
echo   系统架构      %_ARCH%
echo.
echo   %C_DESC%逻辑处理器数含超线程；标称频率取自注册表，非实时频率。%C_RST%
exit /b 0

rem ================================================================
rem  内存
rem ================================================================
:Memory
call :EnsureSysinfo
call :SysValList "_MEMT" "物理内存总量" "Total Physical Memory"
call :SysValList "_MEMF" "可用的物理内存" "Available Physical Memory"

echo.
echo   %C_NAME%内存%C_RST%
echo.
echo   物理内存总量  %_MEMT%
echo   当前可用      %_MEMF%
echo.
echo   %C_DESC%数据取自 systeminfo。内存条明细需要 SMBIOS 查询，%C_RST%
echo   %C_DESC%该能力随 wmic 一起在新版 Windows 上被移除，此处不再提供。%C_RST%
exit /b 0

rem ================================================================
rem  磁盘
rem ================================================================
:Disk
echo.
echo   %C_NAME%各分区可用空间%C_RST%
echo.
set "_FOUND=0"
for %%d in (C D E F G H I J) do if exist %%d:\ call :DiskOne %%d
if "%_FOUND%"=="0" echo   未检测到可访问的本地磁盘
echo.
echo   %C_DESC%只统计本机固定磁盘；网络盘与光驱不在列表内。%C_RST%
exit /b 0

rem ================================================================
rem  显卡与显示器
rem ================================================================
:Gpu
echo.
echo   %C_NAME%显示适配器%C_RST%
echo.
set "_GN=0"
for %%i in (0000 0001 0002 0003 0004) do call :GpuOne %%i
if "%_GN%"=="0" echo   未读取到显示适配器信息
echo.
echo   %C_DESC%显存与实时分辨率需要图形接口查询，此处只列型号与驱动版本。%C_RST%
exit /b 0

rem ================================================================
rem  整机概览
rem ================================================================
:Overview
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :RegGet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" ProductName _PNAME
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" ProcessorNameString _CPU
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0000" DriverDesc _GPU
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemManufacturer _MAKER
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemProductName _MODEL
call :RegGet "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemSerialNumber _SN
call :EnsureSysinfo
call :SysValList "_MEMT" "物理内存总量" "Total Physical Memory"
call :ArchName

echo.
echo   %C_NAME%本机标识%C_RST%
echo.
echo   计算机名      %COMPUTERNAME%
echo   登录用户      %USERDOMAIN%\%USERNAME%
if /i not "%_MAKER%"=="未获取" echo   制造商        %_MAKER%
if /i not "%_MODEL%"=="未获取" echo   型号          %_MODEL%
if /i not "%_SN%"=="未获取" echo   序列号        %_SN%
echo.
echo   %C_NAME%系统%C_RST%
echo.
echo   产品名称      %_PNAME%
echo   内核版本      %IT_OS_VER%    Windows %IT_OS_NAME%
echo   系统架构      %_ARCH%
echo.
echo   %C_NAME%核心配置%C_RST%
echo.
echo   处理器        %_CPU%
echo   逻辑处理器    %NUMBER_OF_PROCESSORS% 个
echo   内存          %_MEMT%
if /i not "%_GPU%"=="未获取" echo   显卡          %_GPU%
echo.
echo   %C_DESC%以上信息可直接抄进机房设备登记表。%C_RST%
exit /b 0

rem ================================================================
rem  子过程：读一个注册表值
rem  用法：call :RegGet "键路径" 值名 返回变量名
rem  取不到时返回"未获取"，调用方不必再判空
rem ================================================================
:RegGet
set "_RGV=未获取"
for /f "tokens=2*" %%a in ('reg query "%~1" /v "%~2" 2^>nul ^| findstr /i /c:"%~2"') do set "_RGV=%%b"
set "%~3=%_RGV%"
exit /b 0

rem ================================================================
rem  子过程：从缓存的 systeminfo 输出里取一行的值
rem  用法：call :SysValList 返回变量 中文标签 英文标签
rem  同时匹配中英文标签，找不到就留"未获取"
rem ================================================================
:SysValList
set "%~1=未获取"
if not defined IT_SI exit /b 0
for /f "tokens=1* delims=:" %%a in ('findstr /b /i /c:"%~2" /c:"%~3" "%IT_SI%" 2^>nul') do call :Trim "%~1" "%%b"
exit /b 0

rem 去掉值前面的空格并回写；单独成段，避免括号块里提前展开
:Trim
set "_TV=%~2"
for /f "tokens=* delims= " %%x in ("%_TV%") do set "_TV=%%x"
if "%_TV%"=="" set "_TV=未获取"
set "%~1=%_TV%"
exit /b 0

rem ================================================================
rem  子过程：把 systeminfo 结果缓存到临时文件
rem  systeminfo 要 2-4 秒，同一轮里多个条目共用一份，避免重复等待
rem ================================================================
:EnsureSysinfo
if defined IT_SI_READY exit /b 0
set "IT_SI=%TEMP%\itb_sysinfo.txt"
if exist "%IT_SI%" del /f /q "%IT_SI%" >nul 2>&1
systeminfo > "%IT_SI%" 2>nul
if not exist "%IT_SI%" set "IT_SI="
set "IT_SI_READY=1"
exit /b 0

rem ================================================================
rem  子过程：架构名转成可读文字
rem ================================================================
:ArchName
set "_ARCH=%PROCESSOR_ARCHITECTURE%"
if /i "%_ARCH%"=="x86" set "_ARCH=x86（32 位）"
if /i "%_ARCH%"=="AMD64" set "_ARCH=x64（64 位）"
if /i "%_ARCH%"=="ARM64" set "_ARCH=ARM64（64 位）"
exit /b 0

rem ================================================================
rem  子过程：打印一个分区的可用空间
rem  BAT 的 set /a 只有 32 位，几十 GB 的字节数一定溢出，
rem  因此用字符串截断去掉后 9 位，得到十进制 GB 近似值
rem ================================================================
:DiskOne
set "_D=%~1"
set "_BYTES="
for /f "tokens=3" %%a in ('dir /-c %_D%:\ 2^>nul ^| findstr /i /c:"可用字节" /c:"bytes free"') do set "_BYTES=%%a"
if not defined _BYTES goto :DiskOneFail
set "_FOUND=1"
set "_GB=%_BYTES:~0,-9%"
if "%_GB%"=="" set "_GB=0"
echo   %_D%:           可用约 %_GB% GB    （%_BYTES% 字节）
exit /b 0
:DiskOneFail
set "_FOUND=1"
echo   %_D%:           可用空间未获取
exit /b 0

rem ================================================================
rem  子过程：打印一块显卡
rem ================================================================
:GpuOne
set "_DESC="
set "_DRV="
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\%~1" DriverDesc _DESC
if /i "%_DESC%"=="未获取" exit /b 0
set /a _GN+=1
echo   %_GN%. %_DESC%
call :RegGet "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\%~1" DriverVersion _DRV
if /i not "%_DRV%"=="未获取" echo       驱动版本  %_DRV%
exit /b 0
