@echo off
cd /d "%~dp0"
python tool\local.py --install
if errorlevel 1 pause
