@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot
echo Importing with %GODOT%
"%GODOT%" --path . --headless --import
echo.
if exist ".godot\global_script_class_cache.cfg" (
  echo Imported. Class names are registered.
) else (
  echo Import ran but the class cache is missing. Open the project in the Godot editor once.
)
pause
exit /b 0

:nogodot
echo Could not find Godot. Put its full path on one line in %~dp0godot_path.txt
pause
exit /b 1
