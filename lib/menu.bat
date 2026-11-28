@echo off
rem ================================================================
rem  menu.bat - 菜单引擎
rem  职责：渲染菜单 -> 读键 -> 更新选中项 -> 回传结果（含数字直选）
rem  输入：IT_MENU_COUNT / IT_MENU_n_NAME / IT_MENU_n_DESC
rem        IT_MENU_TITLE / IT_MENU_HINT
rem  输出：IT_MENU_SEL    = 选中项序号（1 起）
rem        IT_MENU_RESULT = OK（确认） / BACK（返回上一级）
rem  约定：本文件不执行任何业务逻辑，只负责"选哪个"。
rem  注意：本文件刻意不使用 setlocal。因为它内部会调用 input.bat，
rem        而 setlocal/endlocal 会把子调用写入的变量回滚到进入前的快照，
rem        导致按键脚本等状态被清掉。故所有临时变量统一加 IT_ 前缀，
rem        延迟展开由入口脚本开启并被继承。
rem ================================================================

if /i not "%~1"==":Run" exit /b 0

set "IT_CNT=%IT_MENU_COUNT%"
if not defined IT_CNT set "IT_CNT=0"
if %IT_CNT%==0 (set "IT_MENU_RESULT=BACK" & exit /b 0)

set "IT_SEL=1"
set "IT_RESULT="
set "IT_EMPTY=0"

:Loop
call "%~dp0ui.bat" :Draw %IT_SEL%
call "%~dp0input.bat" :Read
set "K=!IT_KEY!"

if /i "!K!"=="UP" (
    set /a IT_SEL-=1
    if !IT_SEL! lss 1 set "IT_SEL=%IT_CNT%"
    goto :Loop
)
if /i "!K!"=="DOWN" (
    set /a IT_SEL+=1
    if !IT_SEL! gtr %IT_CNT% set "IT_SEL=1"
    goto :Loop
)
if /i "!K!"=="HOME" (set "IT_SEL=1" & goto :Loop)
if /i "!K!"=="END"  (set "IT_SEL=%IT_CNT%" & goto :Loop)
if /i "!K!"=="PGUP" (set "IT_SEL=1" & goto :Loop)
if /i "!K!"=="PGDN" (set "IT_SEL=%IT_CNT%" & goto :Loop)

if /i "!K!"=="ENTER" (set "IT_RESULT=OK"   & goto :Done)
if /i "!K!"=="ESC"   (set "IT_RESULT=BACK" & goto :Done)
if /i "!K!"=="LEFT"  (set "IT_RESULT=BACK" & goto :Done)
if /i "!K!"=="QUIT"  (set "IT_RESULT=BACK" & goto :Done)

rem 数字键直选：D1-D9
if /i "!K:~0,1!"=="D" (
    set "IT_N=!K:~1!"
    if !IT_N! geq 1 if !IT_N! leq %IT_CNT% (
        set "IT_SEL=!IT_N!"
        set "IT_RESULT=OK"
        goto :Done
    )
)

rem 无法读取原始按键时（stdin 被重定向 / PowerShell 不可用）：退化为行输入
if /i "!K!"=="FALLBACK" goto :Fallback
goto :Loop

:Fallback
echo.
echo   请输入编号并回车，输入 q 返回
set "IT_N="
set /p "IT_N=> "
if defined IT_N goto :FallbackParse
rem 连续空输入说明输入流已结束，避免无人值守时空转
set /a IT_EMPTY+=1
if !IT_EMPTY! geq 3 (
    echo.
    echo   输入流已结束，返回上一级。
    set "IT_RESULT=BACK"
    goto :Done
)
goto :Loop

:FallbackParse
set "IT_EMPTY=0"
set "IT_N=!IT_N: =!"
if /i "!IT_N!"=="q" (set "IT_RESULT=BACK" & goto :Done)
set /a "IT_N2=!IT_N!" 2>nul
if defined IT_N2 if !IT_N2! geq 1 if !IT_N2! leq !IT_CNT! (
    set "IT_SEL=!IT_N2!"
    set "IT_RESULT=OK"
    goto :Done
)
goto :Loop

:Done
cls
set "IT_MENU_SEL=%IT_SEL%"
set "IT_MENU_RESULT=%IT_RESULT%"
exit /b 0
