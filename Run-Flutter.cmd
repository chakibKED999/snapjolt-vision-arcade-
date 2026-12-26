@echo off
cd /d "%~dp0"
python tool\local.py --android
if errorlevel 1 pause
