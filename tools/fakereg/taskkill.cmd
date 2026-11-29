@echo off
rem ================================================================
rem  tools\fakereg\taskkill.cmd - stand-in for taskkill.exe during testing
rem  Not shipped. Lets the "restart Explorer" branch of modules\files.bat
rem  be exercised without actually killing the desktop: the call is only
rem  recorded, the real explorer.exe keeps running.
rem
rem  Prepend this folder to PATH together with the fake reg, and pass
rem  IT_FS_RESTART=Y.
rem ================================================================

>> "%~dp0restart.log" echo %DATE% %TIME% taskkill %*
exit /b 0
