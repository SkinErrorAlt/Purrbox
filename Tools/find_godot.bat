@echo off
set "GODOT="
set "SCREEN="
set "SCREENNUM="
if exist "%~dp0screen.txt" set /p SCREENNUM=<"%~dp0screen.txt"
if defined SCREENNUM set "SCREEN=--screen %SCREENNUM%"
set "WANT=%~1"

if exist "%~dp0godot_path.txt" (
  set /p GODOT=<"%~dp0godot_path.txt"
)
if defined GODOT if exist "%GODOT%" exit /b 0
set "GODOT="

if /i "%WANT%"=="console" (
  call :hunt "%USERPROFILE%" console
  if defined GODOT exit /b 0
  call :hunt "%USERPROFILE%\Desktop" console
  if defined GODOT exit /b 0
  call :hunt "%USERPROFILE%\Downloads" console
  if defined GODOT exit /b 0
)

call :hunt "%USERPROFILE%" plain
if defined GODOT exit /b 0
call :hunt "%USERPROFILE%\Desktop" plain
if defined GODOT exit /b 0
call :hunt "%USERPROFILE%\Downloads" plain
if defined GODOT exit /b 0

where godot.exe >nul 2>&1
if %errorlevel%==0 (
  for /f "delims=" %%f in ('where godot.exe') do (
    set "GODOT=%%f"
    exit /b 0
  )
)
exit /b 1

:hunt
if not exist "%~1" exit /b 0
for /d %%d in ("%~1\Godot*") do (
  if /i "%~2"=="console" (
    for /f "delims=" %%f in ('dir /b /s "%%d\Godot*console.exe" 2^>nul') do (
      set "GODOT=%%f"
      exit /b 0
    )
  ) else (
    for /f "delims=" %%f in ('dir /b /s "%%d\Godot*.exe" 2^>nul ^| findstr /v /i "console"') do (
      set "GODOT=%%f"
      exit /b 0
    )
  )
)
exit /b 0
