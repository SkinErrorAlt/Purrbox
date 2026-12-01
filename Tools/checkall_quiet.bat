@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT exit /b 1
"%GODOT%" --path . --headless --import >nul 2>&1

set FAILED=0
set "LOG=%TEMP%\purrbox_check_q.txt"
call :stage res://Tests/Tests.tscn "ALL TESTS PASSED" tests
call :stage res://Tests/perf/Perf.tscn "PASS: everything within budget" perf
call :stage res://Tests/bench/Bench.tscn "BENCH PASSED" bench
exit /b %FAILED%

:stage
"%GODOT%" --path . %SCREEN% --rendering-driver opengl3 %~1 > "%LOG%" 2>&1
findstr /c:"SCRIPT ERROR" "%LOG%" >nul
if not errorlevel 1 (
  echo   %~3: script errors
  set /a FAILED+=1
  exit /b 0
)
findstr /c:%2 "%LOG%" >nul
if errorlevel 1 (
  echo   %~3: failed
  set /a FAILED+=1
  exit /b 0
)
echo   %~3: ok
exit /b 0
