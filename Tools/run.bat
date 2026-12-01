@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat"
if not defined GODOT goto :nogodot
if not exist ".godot\global_script_class_cache.cfg" (
  echo First run. Importing the project once so class names register.
  "%GODOT%" --path . --headless --import
  echo.
)
echo Using %GODOT%
"%GODOT%" --path . %SCREEN%
exit /b 0

:nogodot
echo Could not find Godot.
echo.
echo Put the full path to your Godot .exe on one line in:
echo   %~dp0godot_path.txt
echo.
pause
exit /b 1
