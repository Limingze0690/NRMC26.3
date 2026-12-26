@echo off
setlocal EnableExtensions
title Minecraft 26.3 垃圾清理

REM 清理运行垃圾的入口脚本，实际逻辑在同目录的 cleanup.ps1
set "ROOT=%~dp0"
if not defined ROOT (
    echo [错误] 无法确定脚本所在目录。
    pause
    exit /b 1
)
if not exist "%ROOT%.minecraft\versions\26.3\26.3.json" (
    echo [错误] 这里不是正确的启动目录: %ROOT%
    echo        请把本脚本放到 .minecraft 所在的同一层目录再运行。
    echo.
    pause
    exit /b 1
)
if not exist "%ROOT%cleanup.ps1" (
    echo [错误] 找不到 cleanup.ps1，它必须和本脚本放在同一目录。
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%cleanup.ps1"
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%