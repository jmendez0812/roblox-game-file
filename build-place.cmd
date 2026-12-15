@echo off
rem Builds the whole game into build\place.rbxl and checks it. Double-click to run.
title Build the Automotive Showdown place
cd /d "%~dp0"
set "PATH=%USERPROFILE%\.rokit\bin;%PATH%"
lune run scripts/build-place
echo.
pause
