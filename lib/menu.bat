@echo off
rem ================================================================
rem  menu.bat - 菜单引擎
rem  职责：渲染菜单 -> 读键 -> 更新选中序号 -> 回传结果（含数字直选）
rem  输入：IT_MENU_COUNT / IT_MENU_n_NAME / IT_MENU_n_DESC
rem        IT_MENU_TITLE / IT_MENU_HINT
rem  输出：IT_MENU_SEL    = 选中项序号（1 起）
rem        IT_MENU_RESULT = OK（确认） / BACK（返回上一层）
rem  约束：本文件不执行任何业务逻辑，只决定"选哪一个"。
rem
rem  关于输入引擎：按键的具体来源由 input.bat 决定（方向键 / 单键直选 /
rem  输入编号兜底），三者都归一化为同一套键码，因此本文件不区分引擎。
rem  唯一区别是只有方向键有"移动选中"的概念，绘制时传 0 让界面不高亮。
rem
rem  注意：本文件故意不使用 setlocal，因为内部会调用 input.bat，一旦在
rem        这里 setlocal/endlocal，子调用里写入的变量会被回滚成调用前的空值，
rem        导致按键脚本状态丢失。所有对外变量统一用 IT_ 前缀，
rem        延迟展开开关由入口脚本设置并被继承。
rem ================================================================

if /i not "%~1"==":Run" exit /b 0

set "IT_CNT=%IT_MENU_COUNT%"
if not defined IT_CNT set "IT_CNT=0"
if %IT_CNT%==0 (set "IT_MENU_RESULT=BACK" & exit /b 0)

set "IT_SEL=1"
set "IT_RESULT="
set "IT_EMPTY=0"

:Loop
rem 方向键引擎才画高亮；单键直选按一下就进去了，高亮只会误导
set "IT_DRAWSEL=%IT_SEL%"
if /i not "%IT_KEYMODE%"=="keys" set "IT_DRAWSEL=0"
call "%~dp0ui.bat" :Draw %IT_DRAWSEL%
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

rem 无法读取原始按键时（标准输入被重定向，或 choice 不可用），
rem 退化为"输入编号后回车"，保证脚本在非交互环境下仍可自动跑通
if /i "!K!"=="FALLBACK" goto :Fallback
goto :Loop

:Fallback
echo.
echo   请输入编号并回车，或直接按 q 返回
set "IT_N="
set /p "IT_N=> "
if defined IT_N goto :FallbackParse
rem 连续三次空输入说明输入已经结束（例如重定向文件读到底），此时返回。
rem 注意这里不再重绘菜单：输入已经结束，重绘只会刷屏。
set /a IT_EMPTY+=1
if !IT_EMPTY! geq 3 (
    echo.
    echo   输入已结束，返回上一层。
    set "IT_RESULT=BACK"
    goto :Done
)
goto :Fallback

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
