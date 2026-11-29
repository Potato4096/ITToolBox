@echo off
rem ================================================================
rem  lab.bat - 机房维护辅助（进程扫描与列表）
rem
rem  接口：
rem    call lab.bat :Scan "清单文件" "输出文件"
rem        从进程清单里找出正在运行的机房管理软件
rem        输出：每行 PID|进程名（无命中时得到空文件，而不是没有文件）
rem    call lab.bat :List "输出文件"
rem        列出前 20 个进程
rem        输出：每行 序号|进程名|PID
rem
rem  职责：只做"找出是哪些进程"，不做结束动作。结束由调用方先行确认后执行，
rem        保证用户看到的就是将被结束的清单。
rem
rem  实现：用系统自带的 tasklist 拿进程快照，再用 findstr 按清单里的进程名
rem        匹配。整个过程不依赖 PowerShell，也不依赖新版 Windows 已经移除
rem        的 wmic，XP 与 11 行为一致。
rem        清单文件每行格式：进程名|说明，以 ; 开头的行视为注释。
rem ================================================================

if /i "%~1"==":Scan" goto :Scan
if /i "%~1"==":List" goto :List
exit /b 0

rem ================================================================
rem  扫描：清单里列出的进程，谁在运行
rem ================================================================
:Scan
set "_LIST=%~2"
set "_OUT=%~3"
if not defined _OUT set "_OUT=%TEMP%\itb_scan_out.txt"
if exist "%_OUT%" del /f /q "%_OUT%" >nul 2>&1

rem 先落一个空文件：没命中时调用方照样能打开，不需要额外判断文件是否存在
type nul > "%_OUT%"

if not exist "%_LIST%" exit /b 2

call :EnsureTasklist
if not defined IT_TL_OK exit /b 1

rem 把所有进程名拼成一组 findstr 条件，一次匹配完，避免逐条扫全表
set "_PAT="
for /f "usebackq tokens=1 delims=|" %%n in ("%_LIST%") do call :AddPat "%%n"
if not defined _PAT exit /b 0

for /f "tokens=1,2 delims=," %%a in ('findstr /i %_PAT% "%IT_TL%" 2^>nul') do >> "%_OUT%" echo %%~b^|%%~a
exit /b 0

rem ================================================================
rem  列表：方便定位的前 20 个进程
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
rem  子过程：往匹配条件里加一条进程名
rem  空行与 ; 开头的注释行直接跳过
rem ================================================================
:AddPat
set "_L=%~1"
if "%_L%"=="" exit /b 0
if "%_L:~0,1%"==";" exit /b 0
set "_PAT=%_PAT% /c:%_L%"
exit /b 0

rem ================================================================
rem  子过程：写一行进程列表，最多 20 行
rem  用独立行输出，避开括号块里 ">> 与 echo 优先级" 的坑
rem ================================================================
:AddRow
set /a _N+=1
if %_N% gtr 20 exit /b 0
>> "%_OUT%" echo %_N%^|%~1^|%~2
exit /b 0

rem ================================================================
rem  子过程：确认 tasklist 可用并生成进程快照
rem  tasklist 在 XP Home 上缺失，此时直接判失败，由调用方给出提示，
rem  不去猜测其它工具的输出格式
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

rem 空文件或只有几行表头说明 tasklist 没能正常工作
for %%f in ("%IT_TL%") do if %%~zf lss 10 exit /b 1

set "IT_TL_READY=1"
set "IT_TL_OK=1"
exit /b 0
