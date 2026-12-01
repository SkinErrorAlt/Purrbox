@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot

echo Importing so any new class names register.
"%GODOT%" --path . --headless --import >nul 2>&1
echo Using %GODOT%
echo.

set "LOG=%TEMP%\purrbox_perf.txt"
"%GODOT%" --path . %SCREEN% --rendering-driver opengl3 res://Tests/perf/Perf.tscn > "%LOG%" 2>&1
type "%LOG%"
echo.

findstr /c:"SCRIPT ERROR" "%LOG%" >nul
if not errorlevel 1 (
  echo FAIL: the run had script errors, so the numbers above mean nothing.
  pause
  exit /b 1
)
findstr /c:"PASS: everything within budget" "%LOG%" >nul
if errorlevel 1 (
  echo FAIL: the harness did not finish. It never printed a verdict.
  pause
  exit /b 1
)
echo PASS
pause
exit /b 0

:nogodot
echo Could not find Godot.
echo.
echo Put the full path to your Godot .exe on one line in:
echo   %~dp0godot_path.txt
echo.
echo For this one the console build is better, the one ending in _console.exe,
echo otherwise Godot prints nowhere you can see it.
echo.
pause
exit /b 1
