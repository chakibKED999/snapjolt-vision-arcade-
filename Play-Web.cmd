@echo off
cd /d "%~dp0"
python tool\local.py --web
if errorlevel 1 pause
