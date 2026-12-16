@echo off
rem DustFlip: copy the addon into the WoW Forever AddOns folder. Run again after every change.
rem Options: -ResetSettings (also delete saved settings), -AddOnsPath "<path to Interface\AddOns>"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set "DF_RC=%errorlevel%"
echo %cmdcmdline% | find /i "%~0" >nul && pause
exit /b %DF_RC%
