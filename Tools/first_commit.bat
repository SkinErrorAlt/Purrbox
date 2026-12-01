@echo off
cd /d "%~dp0.."
echo Purrbox first commit
echo.
git rev-parse --git-dir >nul 2>&1
if %errorlevel%==0 (
  echo A git repo already exists here. Nothing to do.
  pause
  exit /b 0
)
git init
git add -A
git -c user.name="Ava" -c user.email="heyitsava.bennett@gmail.com" commit -m "Commit zero: docs before code" -m "The docs that define Purrbox, written before line one of the project." -m "Docs/Project.md    the three pillars and the one rule" -m "Docs/Base.md       the eleven pieces of the base" -m "Docs/BuildOrder.md 21 stages and why each sits where it does" -m "Docs/Performance.md the budgets, and the test that fails the build" -m "Docs/Settings.md   settings declared, never coded" -m "Docs/Rules.md      how to work on this" -m "Docs/Decisions.md  why things are the way they are" -m "Modules/           one folder per module, each owning its own docs" -m "" -m "Old Purrbox ran 34 days and 194,000 lines with no version control." -m "That does not happen again."
echo.
git log --oneline
echo.
echo Done. Version control starts here.
pause
