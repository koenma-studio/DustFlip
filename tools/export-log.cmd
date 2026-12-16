@echo off
rem DustFlip: export the disenchant log (/df log) from WoW Forever saved data into the records folder.
rem Options: -GamePath "<path to World of Warcraft\_forever_>", -OutDir "<folder>"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0export-log.ps1" %*
set "DF_RC=%errorlevel%"
echo %cmdcmdline% | find /i "%~0" >nul && pause
exit /b %DF_RC%
