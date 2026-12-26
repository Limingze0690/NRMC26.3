@echo off
setlocal EnableExtensions
title 启动 - 26.3

REM ===================================================================
REM  .minecraft 需与本文件在同一层目录（也可放一份 java 目录作为便携 JDK）
REM  All paths use relative form; move the whole folder and run.
REM ===================================================================
set "ROOT=%~dp0"
set "MC=%ROOT%.minecraft"
set "VER=26.3"
REM 非版本隔离：游戏目录就是 .minecraft，日志/崩溃报告也在这里
set "GAME=%MC%"
set "LOG=%ROOT%logs\latest.log"
set "DEBUGLOG=%ROOT%logs\debug.log"
set "CRDIR=%GAME%\crash-reports"
set "MCFLAG=%TEMP%\mc_%VER%_launch.flag"
set "CRTMP=%TEMP%\mc_%VER%_crash.txt"

if not exist "%MC%" (
    echo [错误] 找不到 %MC%
    echo        本文件必须放在 .minecraft 所在的同一层目录里，请把整个文件夹一起复制。
    echo.
    pause
    exit /b 1
)

REM 必须用 java.exe，不是 javaw.exe，否则日志不会显示在命令行
REM 查找顺序：本文件夹自带的 .\java -^> 常见安装位置的 Java 25 -^> 系统 PATH 中的 java
REM （版本号在 launch_job.ps1 里校验，必须是 Java 25）
set "JAVA=%ROOT%java\bin\java.exe"
if not exist "%JAVA%" for %%J in ("%ProgramFiles%\Java\jdk-25*" "%ProgramFiles%\Eclipse Adoptium\jdk-25*" "%ProgramFiles%\Microsoft\jdk-25*" "%ProgramFiles%\Zulu\zulu-25*" "%ProgramFiles%\BellSoft\LibericaJDK-25*") do if exist "%%~J\bin\java.exe" set "JAVA=%%~J\bin\java.exe"
if not exist "%JAVA%" for /f "delims=" %%J in ('where java.exe 2^>nul') do set "JAVA=%%J"
if not exist "%JAVA%" (
    echo [错误] 找不到 Java 25
    echo        请把 JDK 25 解压到本文件夹的 .\java 目录（确保 java\bin\java.exe 存在），
    echo        或安装 Java 25 后重试。下载: https://adoptium.net/temurin/releases/?version=25
    echo.
    pause
    exit /b 1
)

if not exist "%ROOT%26.3.args" (
    echo [错误] 找不到参数文件 %ROOT%26.3.args
    echo        它必须和本文件放在同一目录（里面是完整的 java 启动参数）。
    echo.
    pause
    exit /b 1
)

if not exist "%ROOT%launch_job.ps1" (
    echo [错误] 找不到 %ROOT%launch_job.ps1
    echo        它必须和本文件放在同一目录。
    echo.
    pause
    exit /b 1
)

REM 记录本次启动时刻，用来判断是否产生了新的崩溃报告
>"%MCFLAG%" echo.

echo 游戏正在启动，请稍候。请不要关闭此窗口，否则游戏也将被关闭。
echo.

REM 命令里全是 .\ 相对路径，所以工作目录必须是 ROOT（不能是 versions 目录）
cd /D "%ROOT%"

REM 本地库目录（非隔离模式下仍按版本存放）不存在就先建好，避免解压原生库失败
set "NATIVES=%MC%\versions\%VER%\26.3-natives"
if not exist "%NATIVES%" mkdir "%NATIVES%" >nul 2>&1
if not exist "%NATIVES%\java" mkdir "%NATIVES%\java" >nul 2>&1
if not exist "%NATIVES%\jna" mkdir "%NATIVES%\jna" >nul 2>&1
if not exist "%NATIVES%\lwjgl" mkdir "%NATIVES%\lwjgl" >nul 2>&1
if not exist "%NATIVES%\netty" mkdir "%NATIVES%\netty" >nul 2>&1

REM 通过 PowerShell 把 Java 进程放进 Job Object，关闭终端时自动结束游戏
REM 同时使用 java.exe，日志会实时显示在命令行
set "JAVA_EXE=%JAVA%"
set "ROOT_DIR=%ROOT%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%launch_job.ps1"

set "RC=%ERRORLEVEL%"

REM ---- 崩溃判定：退出码非 0，或本次运行生成了新的崩溃报告 ----
set "CR="
powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $s=(Get-Item -LiteralPath $env:MCFLAG).LastWriteTime; Get-ChildItem -LiteralPath $env:CRDIR -Filter *.txt | Where-Object { $_.LastWriteTime -gt $s } | Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName" > "%CRTMP%" 2>nul
set /p "CR="<"%CRTMP%"
del "%CRTMP%" >nul 2>&1

if not "%RC%"=="0" goto :crash
if defined CR goto :crash

echo.
echo 游戏已退出。
pause
exit /b 0


:crash
set "RCDESC=未知原因"
if "%RC%"=="0"  set "RCDESC=进程正常结束，但仍生成了崩溃报告"
if "%RC%"=="1"  set "RCDESC=未捕获的 Java 异常"
if "%RC%"=="2"  set "RCDESC=JVM 启动参数错误"
if "%RC%"=="-1" set "RCDESC=JVM 内部错误"
if "%RC%"=="-1073741819" set "RCDESC=0xC0000005 内存访问冲突（显卡驱动 / 原生崩溃）"
if "%RC%"=="3221225477"  set "RCDESC=0xC0000005 内存访问冲突（显卡驱动 / 原生崩溃）"
if "%RC%"=="-1073741571" set "RCDESC=0xC00000FD 栈溢出"
if "%RC%"=="3221225725"  set "RCDESC=0xC00000FD 栈溢出"
if "%RC%"=="-1073740791" set "RCDESC=0xC0000409 栈缓冲区溢出 / 快速失败"
if "%RC%"=="3221226505"  set "RCDESC=0xC0000409 栈缓冲区溢出 / 快速失败"

set "ERRH=[ERROR] 游戏崩溃了 退出代码 %RC%"
powershell -NoProfile -Command "Write-Host ('='*78) -ForegroundColor Red; Write-Host $env:ERRH -ForegroundColor Red; Write-Host ('='*78) -ForegroundColor Red"

echo.
echo  退出代码 : %RC%   %RCDESC%
echo  崩溃时间 : %DATE% %TIME%
echo  游戏目录 : %GAME%
if defined CR (echo  崩溃报告 : %CR%) else (echo  崩溃报告 : 本次没有生成)
echo.

if defined CR (
    echo ---------------- 崩溃报告（前 45 行） ----------------
    powershell -NoProfile -Command "Get-Content -LiteralPath $env:CR -TotalCount 45 -Encoding UTF8"
    echo.
)

echo ---------------- logs\latest.log（最后 25 行） ----------------
if exist "%LOG%" (
    powershell -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 25 -Encoding UTF8"
) else (
    echo  （没有 latest.log，说明 JVM 在加载游戏前就退出了）
    echo  请检查上面打印的 java 路径和内存参数是否存在。
)
echo.

echo  完整日志 : %LOG%
echo  调试日志 : %DEBUGLOG%
echo  崩溃目录 : %CRDIR%
echo.
echo  仍无法解决时，把 debug.log 和崩溃报告一起提供，可以定位到具体 mod。
echo.
pause
exit /b 1