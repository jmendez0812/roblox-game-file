@echo off
rem Starts the Rojo live sync server for Roblox Studio. Double-click to run.
title Rojo sync server - KEEP THIS WINDOW OPEN
cd /d "%~dp0"
echo Keep this window open while you work in Roblox Studio.
echo.
"%USERPROFILE%\.rokit\bin\rojo.exe" serve
echo.
echo The sync server has stopped. Any error is shown above.
pause
