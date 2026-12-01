@echo off
rem ================================================================
rem  modules\language.bat - language selection
rem
rem  The three names come from i18n\names.txt and are always written in
rem  their own script (Simplified Chinese / Traditional Chinese / English),
rem  so a user who cannot read the current interface language can still
rem  recognise the entry for their own language. Everything else comes
rem  from the active language pack.
rem
rem  Switching takes effect immediately: reload the pack, redraw the menu,
rem  then remember the choice in data\config.txt so the next start reuses
rem  it. On the way back the main menu reloads every L_* key, so the whole
rem  program follows the new language.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_LG_TITLE%"
set "IT_MENU_HINT=%L_LG_HINT%"
set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%IT_LGN_1%"
set "IT_MENU_1_DESC=zh-CN"
set "IT_MENU_2_NAME=%IT_LGN_2%"
set "IT_MENU_2_DESC=zh-TW"
set "IT_MENU_3_NAME=%IT_LGN_3%"
set "IT_MENU_3_DESC=en"
set "IT_MENU_4_NAME=%L_MAIN%"
set "IT_MENU_4_KEY=B"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
set "_REQ=zh-CN"
set "_NM=%IT_LGN_1%"
if "%S%"=="2" set "_REQ=zh-TW"
if "%S%"=="2" set "_NM=%IT_LGN_2%"
if "%S%"=="3" set "_REQ=en"
if "%S%"=="3" set "_NM=%IT_LGN_3%"
goto :Pick

:Pick
if not exist "%IT_I18N_DIR%\%_REQ%.txt" goto :PickMissing
call "%IT_LIB%\i18n.bat" :Switch %_REQ%

rem The pack changed, so every label this module shows has to be refreshed
rem before the redraw: its title, the back item, the native names and the
rem permission tag in the footer, otherwise the old language lingers.
set "IT_MENU_TITLE=%L_LG_TITLE%"
set "IT_MENU_HINT=%L_LG_HINT%"
set "IT_MENU_1_NAME=%IT_LGN_1%"
set "IT_MENU_2_NAME=%IT_LGN_2%"
set "IT_MENU_3_NAME=%IT_LGN_3%"
set "IT_MENU_4_NAME=%L_MAIN%"
call "%IT_LIB%\elevate.bat" :Relabel

call "%IT_LIB%\ui.bat" :Draw 0
echo.
echo    %C_OK%%L_LG_DONE% %_NM%%L_LG_DONE2%%C_RST%
echo.
echo    %C_DESC%%L_LG_FILE%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:PickMissing
echo.
echo    %C_ERR%%L_LG_UNSUP%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main
