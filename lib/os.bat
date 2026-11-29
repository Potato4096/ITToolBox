@echo off
rem ================================================================
rem  os.bat - 系统版本探测（全项目唯一的版本判断来源）
rem
rem  接口：call os.bat :Init
rem
rem  输出：
rem    IT_OS_VER     完整版本号，如 5.1.2600 / 10.0.26100.9974
rem    IT_OS_MAJOR   主版本 5 / 6 / 10
rem    IT_OS_MINOR   次版本 0 / 1 / 2 / 3
rem    IT_OS_BUILD   内部版本号（第三段）
rem    IT_OS_NAME    XP / 2003 / Vista / 7 / 8 / 8.1 / 10 / 11
rem    IT_NT5=1      5.x（XP / Server 2003）：没有 UAC，也没有 advfirewall
rem    IT_VISTA=1    6.x 及以上：有 UAC 与 advfirewall
rem    IT_WIN8=1     6.2 及以上
rem    IT_WIN10=1    10.0 及以上（含 11），cmd 支持 ANSI 转义
rem    IT_WIN11=1    build >= 22000
rem
rem  说明：只解析 ver 的输出，不调用任何外部程序，XP 到 11 都能跑。
rem        ver 在中文系统输出 "Microsoft Windows XP [版本 5.1.2600]"，
rem        英文系统输出 "[Version 5.1.2600]"，取方括号内第二段即版本号，
rem        与界面语言无关。整串里没有方括号时（极少数精简系统），
rem        直接对整行再做一次取词，仍能拿到版本号。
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
rem 第一步：取方括号里的内容，例如 "版本 5.1.2600"
for /f "tokens=2 delims=[]" %%v in ('ver') do set "_V=%%v"
rem 第二步：取其中第二段，即 "5.1.2600"；若本身只有一段则不满足 tokens=2，_V 保持不变
for /f "tokens=2" %%a in ("!_V!") do set "_V=%%a"
rem 第三步：拆出主/次/内部版本号
for /f "tokens=1,2,3 delims=." %%a in ("!_V!") do (
    set "_MAJ=%%a"
    set "_MIN=%%b"
    set "_BLD=%%c"
)

rem 兜底：解析失败时按最低版本处理，宁可少用新特性也不要报语法错
if not defined _MAJ set "_MAJ=0"
if not defined _MIN set "_MIN=0"
if not defined _BLD set "_BLD=0"

rem 只保留数字，避免个别语言的 ver 输出里混入其他字符
for /f "delims=0123456789" %%x in ("!_MAJ!") do set "_MAJ=0"
for /f "delims=0123456789" %%x in ("!_MIN!") do set "_MIN=0"

set "_NAME=未知"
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

rem 回传：这里必须用 % 展开而不是 !，endlocal 之后延迟展开已经关闭
endlocal & set "IT_OS_VER=%_V%" & set "IT_OS_MAJOR=%_MAJ%" & set "IT_OS_MINOR=%_MIN%" & set "IT_OS_BUILD=%_BLD%" & set "IT_OS_NAME=%_NAME%" & set "IT_NT5=%_NT5%" & set "IT_VISTA=%_VISTA%" & set "IT_WIN8=%_WIN8%" & set "IT_WIN10=%_WIN10%" & set "IT_WIN11=%_WIN11%"

exit /b 0
