@echo off
cd /d "%~dp0.."
call "%~dp0find_godot.bat" console
if not defined GODOT goto :nogodot

echo Purrbox check, everything
echo Using %GODOT%
echo.
"%GODOT%" --path . --headless --import >nul 2>&1

set FAILED=0
set "LOG=%TEMP%\purrbox_check.txt"

call :stage "tests" res://Tests/Tests.tscn "ALL TESTS PASSED"
call :stage "perf"  res://Tests/perf/Perf.tscn "PASS: everything within budget"
call :stage "bench" res://Tests/bench/Bench.tscn "BENCH PASSED"

echo.
if %FAILED%==0 (
  echo ALL CHECKS PASSED
  echo Safe to commit.
) else (
  echo %FAILED% CHECK^(S^) FAILED
  echo Do not commit this.
)
echo.
pause
exit /b %FAILED%

:stage
echo ---- %~1 ----
"%GODOT%" --path . %SCREEN% --rendering-driver opengl3 %~2 > "%LOG%" 2>&1
findstr /c:"SCRIPT ERROR" "%LOG%" >nul
if not errorlevel 1 (
  echo   FAIL: script errors
  findstr /c:"SCRIPT ERROR" "%LOG%"
  set /a FAILED+=1
  exit /b 0
)
findstr /c:%3 "%LOG%" >nul
if errorlevel 1 (
  echo   FAIL: no verdict, or the verdict was a failure
  type "%LOG%"
  set /a FAILED+=1
  exit /b 0
)
findstr /r /c:"^ok " /c:"^slow" /c:"^soft" /c:"checks in" "%LOG%"
echo   pass
exit /b 0

:nogodot
echo Could not find Godot. Put its full path on one line in %~dp0godot_path.txt
pause
exit /b 1
