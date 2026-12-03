@echo off
rem ================================================================
rem  i18n.bat - language layer (the only source of user visible text)
rem  Job: load i18n\<code>.txt and publish every key as an L_* variable.
rem       Modules only reference L_*; they never know about languages.
rem
rem  Interface:
rem    call i18n.bat :Init          read data\config.txt; if there is none,
rem                                 detect the system language
rem    call i18n.bat :Detect        detect only, no pack loaded
rem    call i18n.bat :Load  code    switch in memory only
rem    call i18n.bat :Switch code   switch and remember the choice
rem    call i18n.bat :Persist       write the current IT_LANG to config.txt
rem
rem  Output: IT_LANG = zh-CN / zh-TW / en
rem
rem  First start: a config file is the user's choice and wins. Without
rem  one, the language comes from Windows - Chinese gets the matching
rem  pack, every other language gets English rather than a guess.
rem
rem  Why the packs are .txt and not .bat:
rem    A .bat holding GBK bytes is still fragile: cmd re-reads a running
rem    batch file by byte offset, and any drift slices comments into
rem    commands. Data files are read line by line instead, so every .bat
rem    here is pure ASCII and all text lives in these packs.
rem
rem  Rules for a pack: one KEY=VALUE per line, ';' starts a comment,
rem  values must not contain " & | < > % ! ^ (cmd syntax characters).
rem ================================================================

rem Locate the packs from this file's own position, so the caller does
rem not have to have set IT_ROOT.
set "IT_I18N_DIR=%~dp0..\i18n"
set "IT_DATA_DIR=%~dp0..\data"

if /i "%~1"==":Init"    goto :Init
if /i "%~1"==":Detect"  goto :Detect
if /i "%~1"==":Load"    goto :Load
if /i "%~1"==":Switch"  goto :Switch
if /i "%~1"==":Persist" goto :Persist
exit /b 0

rem ------------------------------------------------------------ startup
:Init
set "IT_LANG="
if exist "%IT_DATA_DIR%\config.txt" set /p IT_LANG=<"%IT_DATA_DIR%\config.txt"
rem Only strip spaces when there is something to strip: expanding a
rem substring replacement on an undefined variable leaves junk behind
rem instead of nothing, and every later test would see a language that
rem is not one.
if defined IT_LANG set "IT_LANG=%IT_LANG: =%"
if not defined IT_LANG call :Detect
call "%~f0" :Load %IT_LANG%
exit /b 0

rem ------------------------------------------------------------ first run
rem No config file yet: ask Windows what language it runs in, and use a
rem pack only when that language has one. Anything else gets English - a
rem machine set to Japanese is served better by English than by Chinese,
rem and the language menu is one key away.
rem
rem Two keys because no single one exists on every Windows:
rem   LocaleName   Vista and later  (zh-CN, zh-TW, en-US, ...)
rem   sLanguage    XP and 2003      (CHS, CHT, ENU, ...), still written today
rem Both are per-user, which is the right scope: the console belongs to the
rem person logged on, not to the machine.
rem
rem IT_LOCALE may be preset by a test; a real start never has it.
:Detect
if not defined IT_LOCALE for /f "tokens=2,*" %%a in ('reg query "HKCU\Control Panel\International" /v LocaleName 2^>nul ^| findstr /i "REG_SZ"') do set "IT_LOCALE=%%b"
if not defined IT_LOCALE for /f "tokens=2,*" %%a in ('reg query "HKCU\Control Panel\International" /v sLanguage 2^>nul ^| findstr /i "REG_SZ"') do set "IT_LOCALE=%%b"
set "IT_LOCALE=%IT_LOCALE: =%"

rem Chinese is the only language with two packs. zh-Hans / zh-Hant are the
rem script names some images report instead of a region; CHS / CHT are what
rem XP reports. Both spellings of each are accepted.
if /i "%IT_LOCALE:~0,7%"=="zh-Hans" set "IT_LANG=zh-CN"
if /i "%IT_LOCALE:~0,7%"=="zh-Hant" set "IT_LANG=zh-TW"
if /i "%IT_LOCALE:~0,5%"=="zh-CN" set "IT_LANG=zh-CN"
if /i "%IT_LOCALE:~0,5%"=="zh-SG" set "IT_LANG=zh-CN"
if /i "%IT_LOCALE:~0,5%"=="zh-TW" set "IT_LANG=zh-TW"
if /i "%IT_LOCALE:~0,5%"=="zh-HK" set "IT_LANG=zh-TW"
if /i "%IT_LOCALE:~0,5%"=="zh-MO" set "IT_LANG=zh-TW"
if /i "%IT_LOCALE%"=="CHS" set "IT_LANG=zh-CN"
if /i "%IT_LOCALE%"=="CHT" set "IT_LANG=zh-TW"

rem Everything else - English included - is served by the English pack. It
rem is also the answer when the registry says nothing, which is what a
rem stripped image does: an unknown machine gets English, not a guess.
if not defined IT_LANG set "IT_LANG=en"
exit /b 0

rem ------------------------------------------------------------ load a pack
:Load
set "IT_LANG=%~2"
if not defined IT_LANG set "IT_LANG=zh-CN"
if not exist "%IT_I18N_DIR%\%IT_LANG%.txt" set "IT_LANG=zh-CN"
if not exist "%IT_I18N_DIR%\%IT_LANG%.txt" set "IT_LANG="
if not defined IT_LANG exit /b 0

rem for /f reads the file with the active code page (936), which is how the
rem packs are stored, so the text arrives as readable GBK. tokens=1,* keeps
rem every '=' after the first one inside the value.
for /f "usebackq tokens=1,* delims==" %%a in ("%IT_I18N_DIR%\%IT_LANG%.txt") do set "%%a=%%b"
if not defined L_APP set "IT_LANG="

rem Native language names are never translated, so they live in their own
rem pack and are always shown in their own script. Loaded after the pack so
rem a pack can never override them.
if exist "%IT_I18N_DIR%\names.txt" for /f "usebackq tokens=1,* delims==" %%a in ("%IT_I18N_DIR%\names.txt") do set "%%a=%%b"
exit /b 0

rem ------------------------------------------------------------ switch + save
:Switch
call "%~f0" :Load "%~2"
call "%~f0" :Persist
exit /b 0

rem ------------------------------------------------------------ write config
:Persist
if not defined IT_LANG exit /b 0
if not exist "%IT_DATA_DIR%" md "%IT_DATA_DIR%" >nul 2>&1
> "%IT_DATA_DIR%\config.txt" echo %IT_LANG%
exit /b 0
