@echo off
chcp 65001 >nul
title Gyroflow 右键批量稳定化 - 卸载
cd /d "%~dp0"
echo.
echo  正在卸载右键菜单，请稍候...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0安装右键菜单.ps1" -Uninstall
echo.
pause
