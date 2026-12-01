@echo off
cd /d "%~dp0"
call "%~dp0Tools\find_godot.bat"
if not defined GODOT goto :noengine
if not exist ".godot\extension_list.cfg" (
  echo Preparing Purrbox for its first run...
  set "CONSOLE=%GODOT:.exe=_console.exe%"
  call :prepare
  if not exist ".godot\extension_list.cfg" call :prepare
)
start "" "%GODOT%" --path "%~dp0." %SCREEN%
exit /b 0

:prepare
if exist "%CONSOLE%" (
  "%CONSOLE%" --path "%~dp0." --headless --import >nul 2>&1
) else (
  "%GODOT%" --path "%~dp0." --headless --import >nul 2>&1
)
exit /b 0

:noengine
echo Godot is not on this computer yet, so Update.bat will fetch it and open Purrbox.
call "%~dp0Update.bat"
exit /b 0
