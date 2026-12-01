@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0.."

if not exist ".git" (
  echo No git repo here. Run Tools\first_commit.bat first.
  pause
  exit /b 1
)

echo Purrbox save
echo.
echo What changed:
git status --short
echo.

set /p SKIP=Run the checks first? [Y/n] 
if /i not "%SKIP%"=="n" (
  echo.
  call "%~dp0checkall_quiet.bat"
  if errorlevel 1 (
    echo.
    echo Checks failed. Run Tools\checkall.bat to see why.
    set /p ANYWAY=Commit anyway? [y/N] 
    if /i not "!ANYWAY!"=="y" (
      echo Nothing committed.
      pause
      exit /b 1
    )
  ) else (
    echo   all checks passed
  )
)

echo.
for /f "tokens=*" %%d in ('powershell -NoProfile -Command "Get-Date -Format \"yyyy-MM-dd HH:mm\""') do set STAMP=%%d
set "DEFAULT=Work in progress, %STAMP%"

echo Name this commit. Press enter for: %DEFAULT%
set "MSG="
set /p MSG=^> 
if "!MSG!"=="" set "MSG=%DEFAULT%"

echo.
set "NOTE="
set /p NOTE=Anything else worth knowing? Press enter to skip: 

git add -A
if "!NOTE!"=="" (
  git -c user.name="Ava" -c user.email="heyitsava.bennett@gmail.com" commit -m "!MSG!"
) else (
  git -c user.name="Ava" -c user.email="heyitsava.bennett@gmail.com" commit -m "!MSG!" -m "!NOTE!"
)

echo.
git log --oneline -5
echo.
pause
