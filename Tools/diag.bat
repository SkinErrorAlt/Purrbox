@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot
"%GODOT%" --path . --headless --import >nul 2>&1
"%GODOT%" --path . %SCREEN% --rendering-driver opengl3 res://Tests/diag/Diag.tscn
echo.
pause
exit /b 0

:nogodot
echo Could not find Godot. Put its full path on one line in %~dp0godot_path.txt
pause
exit /b 1
