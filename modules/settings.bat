@echo off
rem ================================================================
rem  modules\settings.bat - 设置与关于
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=设置与关于"
set "IT_MENU_HINT=版本、快捷键与运行环境"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=版本信息"
set "IT_MENU_1_DESC=工具箱版本、所在路径与当前权限"
set "IT_MENU_2_NAME=快捷键说明"
set "IT_MENU_2_DESC=菜单操作方式一览"
set "IT_MENU_3_NAME=运行环境自检"
set "IT_MENU_3_DESC=检测终端能力、依赖组件与数据文件"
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
echo   根目录    %IT_ROOT%
if "%IT_ADMIN%"=="1" (
    echo   权限      %C_OK%管理员（动作为原地执行，不再弹窗）%C_RST%
) else (
    echo   权限      %C_WARN%普通用户（动作执行前按需申请提权）%C_RST%
)
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 设置与关于 / 快捷键说明
echo.
echo   %C_NAME%上下方向键%C_RST%      在同级菜单项之间移动选中
echo   %C_NAME%Enter%C_RST%           确认并进入选中项
echo   %C_NAME%数字键%C_RST%          直接选中对应编号并进入
echo   %C_NAME%Esc / 左方向键%C_RST%  返回上一级菜单
echo   %C_NAME%Home / End%C_RST%      跳到首项 / 末项
echo   %C_NAME%q%C_RST%               退出当前菜单层
echo.
echo   %C_DESC%在标准输入被重定向时，自动退化为输入编号后回车。%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 设置与关于 / 运行环境自检
echo.
if "%IT_VT%"=="1" (
    echo   ANSI 转义    %C_OK%可用，界面启用配色%C_RST%
) else (
    echo   ANSI 转义    %C_WARN%不可用，界面使用纯文本模式%C_RST%
)
powershell -NoProfile -Command "Write-Host ('   PowerShell   ' + $PSVersionTable.PSVersion.ToString())" 2>nul
if errorlevel 1 echo   PowerShell   %C_ERR%不可用，方向键与提权都将失效%C_RST%
if "%IT_ADMIN%"=="1" (
    echo   当前权限     %C_OK%管理员%C_RST%
) else (
    echo   当前权限     %C_WARN%普通用户，需要时会申请提权%C_RST%
)
if exist "%IT_LIB%\elevate.bat" if exist "%IT_LIB%\elevate.ps1" (
    echo   提权组件     %C_OK%已就绪%C_RST%
) else (
    echo   提权组件     %C_ERR%缺失：lib\elevate.bat 或 lib\elevate.ps1%C_RST%
)
echo   代码页       936（运行时，退出后恢复）
echo.
if exist "%IT_DATA%\classroom-apps.txt" (
    echo   进程清单     %C_OK%已就绪%C_RST%
) else (
    echo   进程清单     %C_ERR%缺失：data\classroom-apps.txt%C_RST%
)
if exist "%IT_LIB%\info.ps1" (
    echo   信息采集     %C_OK%已就绪%C_RST%
) else (
    echo   信息采集     %C_ERR%缺失：lib\info.ps1%C_RST%
)
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main
