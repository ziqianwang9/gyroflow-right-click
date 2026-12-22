@echo off
chcp 65001 >nul
title Gyroflow 右键批量稳定化 - 彻底卸载
cd /d "%~dp0"
echo.
echo  ================================================
echo   Gyroflow 右键批量稳定化 —— 彻底卸载
echo  ================================================
echo.
echo  此操作会删除以下内容，且无法撤销：
echo    1. 「Gyroflow 批量稳定化」右键菜单（6 处）
echo    2. 整个工具文件夹及其中所有文件：
echo       %~dp0
echo       含 Gyroflow 程序、脚本、图标、日志、待处理视频
echo.
set "CONFIRM="
set /p CONFIRM="  确定要彻底卸载吗？输入 Y 回车继续，其余任意键取消："
if /i not "%CONFIRM%"=="Y" (
  echo.
  echo  已取消，未做任何改动。
  pause
  exit /b 0
)
echo.
echo  正在彻底卸载，请稍候...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0安装右键菜单.ps1" -UninstallAll
echo.
echo  卸载完成，此窗口即将关闭。
timeout /t 2 /nobreak >nul
exit /b 0
