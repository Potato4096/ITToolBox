@echo off
rem ================================================================
rem  modules\help.bat - help page
rem
rem  A plain display page with no sub menu: print, wait, return.
rem  Every line comes from the language pack, one key per entry, so each
rem  language can wrap its own text without touching this file.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

call "%IT_LIB%\ui.bat" :Header "%L_HP_TITLE%"
echo.

echo   %C_NAME%%L_HP_NAV_T%%C_RST%
echo     %L_HP_NAV1%
echo     %L_HP_NAV2%
echo     %L_HP_NAV3%
echo.

echo   %C_NAME%%L_HP_PERM_T%%C_RST%
echo     %L_HP_PERM1%
echo     %L_HP_PERM2%
echo     %L_HP_PERM3%
echo     %L_HP_PERM4%
echo     %L_HP_PERM5%
echo     %L_HP_PERM6%
echo     %L_HP_PERM7%
echo.

echo   %C_NAME%%L_HP_PWR_T%%C_RST%
echo     %L_HP_PWR1%
echo     %L_HP_PWR2%
echo.

echo   %C_NAME%%L_HP_QA_T%%C_RST%
echo     %L_HP_QA1%
echo     %L_HP_QA2%
echo.

echo   %C_NAME%%L_HP_LANG_T%%C_RST%
echo     %L_HP_LANG1%
echo     %L_HP_LANG2%
echo.

echo   %C_NAME%%L_HP_ENC_T%%C_RST%
echo     %L_HP_ENC1%
echo     %L_HP_ENC2%
echo.

echo   %C_NAME%%L_HP_ISSUE_T%%C_RST%
echo     %L_HP_ISSUE1%
echo     %L_HP_ISSUE2%
echo     %L_HP_ISSUE3%
echo     %L_HP_ISSUE4%
echo.

call "%IT_LIB%\core.bat" :Wait
goto :EOF
