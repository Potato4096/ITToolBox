@echo off
rem ================================================================
rem  modules\settings.bat - 设置与关于
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=设置与关于"
set "IT_MENU_HINT=版本、操作方式与运行环境"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=版本信息"
set "IT_MENU_1_DESC=工具箱版本、所在路径与当前权限"
set "IT_MENU_2_NAME=操作方式"
set "IT_MENU_2_DESC=当前生效的菜单操作方式"
set "IT_MENU_3_NAME=运行环境自检"
set "IT_MENU_3_DESC=检测系统版本、依赖组件与数据文件"
set "IT_MENU_4_NAME=返回主菜单"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 设置与关于 / 版本信息
echo.
echo   名称      ITToolBox（信息技术工具箱）
echo   版本      v%IT_VERSION%
echo   定位      中小学信息技术课 / 机房日常维护
echo   架构      模块化批处理，注册表驱动菜单
echo   兼容      Windows XP 至 Windows 11
echo   根目录    %IT_ROOT%
echo   运行系统  Windows %IT_OS_NAME%（%IT_OS_VER%）
if "%IT_ADMIN%"=="1" (
    echo   权限      %C_OK%管理员（动作为原地执行，不再弹窗）%C_RST%
) else (
    echo   权限      %C_WARN%普通用户（动作执行前按需申请提权）%C_RST%
)
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 设置与关于 / 操作方式
echo.
if /i "%IT_KEYMODE%"=="keys" goto :ACT_2_Keys

echo   当前模式   %C_NAME%单键直选%C_RST%（本系统未使用 PowerShell）
echo.
echo   %C_NAME%数字键%C_RST%      按对应编号立即进入，不需要回车
echo   %C_NAME%0%C_RST%           返回上一级菜单
echo.
echo   %C_DESC%这种方式只用系统自带的 choice 命令，XP 到 11 都能用。%C_RST%
echo   %C_DESC%如果希望用方向键移动，可在启动前执行：%C_RST%
echo   %C_DESC%  set IT_KEYMODE_FORCE=keys%C_RST%
echo   %C_DESC%（需要系统里有 PowerShell）%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Keys
echo   当前模式   %C_NAME%方向键%C_RST%（本系统检测到 PowerShell）
echo.
echo   %C_NAME%上下方向键%C_RST%      在同级菜单项之间移动选中
echo   %C_NAME%Enter%C_RST%           确认并进入选中项
echo   %C_NAME%数字键%C_RST%          直接选中对应编号并进入
echo   %C_NAME%Esc / 左方向键%C_RST%  返回上一级菜单
echo   %C_NAME%Home / End%C_RST%      跳到首项 / 末项
echo   %C_NAME%q%C_RST%               退出当前菜单层
echo.
echo   %C_DESC%想改用单键直选（不再启动 PowerShell）时，%C_RST%
echo   %C_DESC%可在启动前执行：set IT_KEYMODE_FORCE=choice%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 设置与关于 / 运行环境自检
echo.
echo   系统版本     Windows %IT_OS_NAME%（%IT_OS_VER%  内部版本 %IT_OS_BUILD%）
if "%IT_VT%"=="1" (
    echo   终端配色     %C_OK%可用，界面启用颜色%C_RST%
) else (
    echo   终端配色     %C_WARN%不可用，界面使用纯文本模式%C_RST%
)
if /i "%IT_KEYMODE%"=="keys" (
    echo   输入方式     方向键（PowerShell）
) else (
    echo   输入方式     单键直选（choice.exe，无需 PowerShell）
)
if exist "%SystemRoot%\System32\choice.exe" (
    echo   choice       %C_OK%已就绪%C_RST%
) else (
    echo   choice       %C_ERR%缺失，菜单将退化为输入编号后回车%C_RST%
)
if exist "%SystemRoot%\System32\tasklist.exe" (
    echo   tasklist     %C_OK%已就绪，可列举进程%C_RST%
) else (
    echo   tasklist     %C_WARN%缺失（XP 家庭版常见），进程列举不可用%C_RST%
)
if exist "%SystemRoot%\System32\cscript.exe" (
    echo   脚本宿主     %C_OK%cscript 已就绪%C_RST%
) else (
    echo   脚本宿主     %C_ERR%cscript 缺失，将无法申请管理员权限%C_RST%
)
if exist "%IT_LIB%\elevate.bat" if exist "%IT_LIB%\elevate.vbs" (
    echo   提权组件     %C_OK%已就绪%C_RST%
) else (
    echo   提权组件     %C_ERR%缺失：lib\elevate.bat 或 lib\elevate.vbs%C_RST%
)
if exist "%IT_LIB%\info.bat" (
    echo   信息采集     %C_OK%已就绪%C_RST%
) else (
    echo   信息采集     %C_ERR%缺失：lib\info.bat%C_RST%
)
if exist "%IT_LIB%\power.bat" (
    echo   电源组件     %C_OK%已就绪%C_RST%
) else (
    echo   电源组件     %C_ERR%缺失：lib\power.bat%C_RST%
)
if exist "%IT_DATA%\classroom-apps.txt" (
    echo   进程清单     %C_OK%已就绪%C_RST%
) else (
    echo   进程清单     %C_ERR%缺失：data\classroom-apps.txt%C_RST%
)
if "%IT_ADMIN%"=="1" (
    echo   当前权限     %C_OK%管理员%C_RST%
) else (
    echo   当前权限     %C_WARN%普通用户，需要时会申请提权%C_RST%
)
echo   运行代码页   936（退出时自动恢复原值）
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main
