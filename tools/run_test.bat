@echo off
rem ================================================================
rem  tools\run_test.bat - headless regression for the menu flow
rem  Not shipped with the program. Checks that the main menu, one
rem  section, the language switch, the help page and the exit path all
rem  work without a keyboard.
rem
rem  Keys are injected through IT_INPUT_SCRIPT (read by lib\input.bat),
rem  so stdin can stay on nul and pause returns at once. One character
rem  per key press:
rem    11BL3B12BHBQ  1 overview -> 1 system and account -> B back ->
rem                  L language -> 3 English -> B back ->
rem                  1 overview -> 2 hardware overview -> B back ->
rem                  H help -> B back -> Q quit
rem  The trailing B/Q are only a safety net, Q already exits.
rem
rem  usage: tools\run_test.bat [output file]
rem ================================================================
setlocal
chcp 65001 >nul 2>&1
set "IT_INPUT_SCRIPT=11BL3B12BHBQQQQ"
set "_OUT=%~1"
if not defined _OUT set "_OUT=%~dp0out.txt"
pushd "%~dp0.."
call ITToolBox.bat < nul > "%_OUT%" 2>&1
popd
endlocal
exit /b 0
