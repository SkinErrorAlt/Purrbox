@echo off
cd /d "%~dp0.."
set MSG=%*
if "%MSG%"=="" set MSG=Work in progress
git add -A
git -c user.name="Ava" -c user.email="heyitsava.bennett@gmail.com" commit -m "%MSG%"
echo.
git log --oneline -5
echo.
pause
