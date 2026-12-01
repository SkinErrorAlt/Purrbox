@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot
set "CONSOLE=%GODOT:_console.exe=.exe%"
set "CONSOLE=%CONSOLE:.exe=_console.exe%"
if exist "%CONSOLE%" set "GODOT=%CONSOLE%"
if not exist ".godot\imported" "%GODOT%" --path . --headless --import >nul 2>&1
"%GODOT%" --path . --headless --script res://Tools/wire.gd -- %*
exit /b %errorlevel%

:nogodot
echo Could not find Godot. Put its full path on one line in %~dp0godot_path.txt
exit /b 1
