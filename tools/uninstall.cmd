@echo off
rem DustFlip: remove the addon from the WoW Forever AddOns folder. Saved settings are kept.
rem Options: -ResetSettings (also delete saved settings; close the game first)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Uninstall %*
set "DF_RC=%errorlevel%"
echo %cmdcmdline% | find /i "%~0" >nul && pause
exit /b %DF_RC%
