@echo off
rem ================================================================
rem  modules\settings.bat - settings and about
rem  Module contract: see the header of modules\system.bat.
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_ST_TITLE%"
set "IT_MENU_HINT=%L_ST_HINT%"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_ST_1N%"
set "IT_MENU_1_DESC=%L_ST_1D%"
set "IT_MENU_2_NAME=%L_ST_2N%"
set "IT_MENU_2_DESC=%L_ST_2D%"
set "IT_MENU_3_NAME=%L_ST_3N%"
set "IT_MENU_3_DESC=%L_ST_3D%"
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
call "%IT_LIB%\ui.bat" :Header "%L_ST_TITLE% / %L_ST_1N%"
echo.
echo   %L_ST_NAME%	%L_ST_NAME_V%
echo   %L_ST_VER%	v%IT_VERSION%
echo   %L_ST_ROLE%	%L_ST_ROLE_V%
echo   %L_ST_ARCH%	%L_ST_ARCH_V%
echo   %L_ST_COMPAT%	Windows XP - 11
echo   %L_ST_ROOT%	%IT_ROOT%
echo   %L_ST_SYS%	Windows %IT_OS_NAME% (%IT_OS_VER%)
if "%IT_ADMIN%"=="1" (
    echo   %L_ST_PERM%	%C_OK%%L_ST_PERM_ADMIN%%C_RST%
) else (
    echo   %L_ST_PERM%	%C_WARN%%L_ST_PERM_USER%%C_RST%
)
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_ST_TITLE% / %L_ST_2N%"
echo.
if /i "%IT_KEYMODE%"=="keys" goto :ACT_2_Keys

echo   %L_ST_MODE%	%C_NAME%%L_ST_MODE_CHOICE%%C_RST%
echo.
echo   %C_NAME%%L_ST_M_KEY%%C_RST%      %L_ST_M_KEYD%
echo   %C_NAME%%L_ST_M_ZERO%%C_RST%      %L_ST_M_ZEROD%
echo.
echo   %C_DESC%%L_ST_M_NOTE1%%C_RST%
echo   %C_DESC%%L_ST_M_NOTE2%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Keys
echo   %L_ST_MODE%	%C_NAME%%L_ST_MODE_KEYS%%C_RST%
echo.
echo   %C_NAME%%L_ST_M_UD%%C_RST%      %L_ST_M_UDD%
echo   %C_NAME%%L_ST_M_EN%%C_RST%      %L_ST_M_END%
echo   %C_NAME%%L_ST_M_KEY%%C_RST%      %L_ST_M_KEYD%
echo   %C_NAME%%L_ST_M_ESC%%C_RST%      %L_ST_M_ESCD%
echo   %C_NAME%%L_ST_M_HE%%C_RST%      %L_ST_M_HED%
echo.
echo   %C_DESC%%L_ST_M_NOTE3%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_ST_TITLE% / %L_ST_3N%"
echo.
echo   %L_ST_SYSVER%	Windows %IT_OS_NAME% (%IT_OS_VER%  build %IT_OS_BUILD%)
if "%IT_VT%"=="1" (
    echo   %L_ST_COLOR%	%C_OK%%L_ST_COLOR_ON%%C_RST%
) else (
    echo   %L_ST_COLOR%	%C_WARN%%L_ST_COLOR_OFF%%C_RST%
)
if /i "%IT_KEYMODE%"=="keys" (
    echo   %L_ST_INPUT%	%L_ST_INPUT_KEYS%
) else (
    echo   %L_ST_INPUT%	%L_ST_INPUT_CHOICE%
)
if exist "%SystemRoot%\System32\choice.exe" (
    echo   choice       %C_OK%%L_ST_OK%%C_RST%
) else (
    echo   choice       %C_ERR%%L_ST_CHOICE_NO%%C_RST%
)
if exist "%SystemRoot%\System32\tasklist.exe" (
    echo   tasklist     %C_OK%%L_ST_TL_OK%%C_RST%
) else (
    echo   tasklist     %C_WARN%%L_ST_TL_NO%%C_RST%
)
if exist "%SystemRoot%\System32\cscript.exe" (
    echo   cscript      %C_OK%%L_ST_CS_OK%%C_RST%
) else (
    echo   cscript      %C_ERR%%L_ST_CS_NO%%C_RST%
)
if exist "%IT_ROOT%\i18n\zh-CN.txt" (
    echo   i18n         %C_OK%%L_ST_OK%%C_RST%
) else (
    echo   i18n         %C_ERR%%L_ST_NO%%C_RST%
)
rem Only the interface is checked: the engines it used to call are being
rem rewritten, so their absence is the normal state right now, not a fault.
if exist "%IT_LIB%\elevate.bat" (
    echo   elevate      %C_OK%%L_ST_ELEV_IF%%C_RST%
) else (
    echo   elevate      %C_ERR%%L_ST_ELEV_NO%%C_RST%
)
if exist "%IT_LIB%\info.bat" (
    echo   info         %C_OK%%L_ST_OK%%C_RST%
) else (
    echo   info         %C_ERR%%L_ST_INFO_NO%%C_RST%
)
if exist "%IT_LIB%\power.bat" (
    echo   power        %C_OK%%L_ST_OK%%C_RST%
) else (
    echo   power        %C_ERR%%L_ST_PW_NO%%C_RST%
)
if exist "%IT_DATA%\classroom-apps.txt" (
    echo   applist      %C_OK%%L_ST_OK%%C_RST%
) else (
    echo   applist      %C_ERR%%L_ST_APPS_NO%%C_RST%
)
if exist "%IT_I18N_DIR%\%IT_LANG%.txt" (
    echo   %L_ST_LANG_N%	%C_OK%%IT_LANG%%C_RST%
) else (
    echo   %L_ST_LANG_N%	%C_ERR%%L_ST_LANG_NO%%C_RST%
)
if "%IT_ADMIN%"=="1" (
    echo   %L_ST_CURPERM%	%C_OK%%L_ST_ADMIN%%C_RST%
) else (
    echo   %L_ST_CURPERM%	%C_WARN%%L_ST_STD%%C_RST%
)
echo   %L_ST_CP%	%L_ST_CP_V%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main
