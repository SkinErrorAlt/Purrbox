@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot
"%GODOT%" --path . --headless --import >nul 2>&1

set "LOG=%TEMP%\purrbox_shots.txt"
"%GODOT%" --path . %SCREEN% --rendering-driver opengl3 res://Tests/shot/Shot.tscn > "%LOG%" 2>&1
type "%LOG%"
echo.
findstr /c:"SCRIPT ERROR" "%LOG%" >nul
if not errorlevel 1 (
  echo FAIL: script errors, no shots taken.
  pause
  exit /b 1
)
echo Shots are in %APPDATA%\Godot\app_userdata\Purrbox\shots
pause
exit /b 0

:nogodot
echo Could not find Godot. Put its full path on one line in %~dp0godot_path.txt
pause
exit /b 1
