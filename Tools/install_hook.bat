@echo off
cd /d "%~dp0.."
if not exist ".git" (
  echo No git repo here. Run Tools\first_commit.bat first.
  pause
  exit /b 1
)
if not exist ".git\hooks" mkdir ".git\hooks"
> ".git\hooks\pre-commit" echo #!/bin/sh
>> ".git\hooks\pre-commit" echo echo "Purrbox pre-commit: running the checks"
>> ".git\hooks\pre-commit" echo cmd.exe //c "Tools\\checkall_quiet.bat"
>> ".git\hooks\pre-commit" echo if [ $? -ne 0 ]; then
>> ".git\hooks\pre-commit" echo   echo "Checks failed. Commit refused. Run Tools\\checkall.bat to see why."
>> ".git\hooks\pre-commit" echo   exit 1
>> ".git\hooks\pre-commit" echo fi
>> ".git\hooks\pre-commit" echo exit 0
echo Installed .git\hooks\pre-commit
echo A commit will now run the tests, the perf harness and the bench first,
echo and be refused if any of them fail.
echo.
echo To commit anyway in an emergency: git commit --no-verify
pause
