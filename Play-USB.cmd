@echo off
cd /d "%~dp0"
python tool\local.py --usb
if errorlevel 1 pause
