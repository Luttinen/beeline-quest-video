@echo off
setlocal
cd /d "%~dp0panel"
if not defined WOW_FOREVER_DIR set "WOW_FOREVER_DIR=%ProgramFiles(x86)%\World of Warcraft\_forever_"
if not exist "%WOW_FOREVER_DIR%\Interface\AddOns\Beeline_Video\Video.lua" set /p "WOW_FOREVER_DIR=WoW _forever_ folder: "
set "BEELINE_VIDEO_ADDON=%WOW_FOREVER_DIR%\Interface\AddOns\Beeline_Video"
if not exist "%BEELINE_VIDEO_ADDON%\Video.lua" goto fail
if not exist .venv\Scripts\python.exe py -3 -m venv .venv
if errorlevel 1 goto fail
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 goto fail
if not exist node_modules\electron\dist\electron.exe call npm.cmd ci
if errorlevel 1 goto fail
call npm.cmd start
if errorlevel 1 goto fail
exit /b
:fail
echo Check the WoW folder, Python 3.10-3.13 and Node.js with npm.
pause
exit /b 1
