# ===== 启动前检查：Minecraft 26.3 / NeoForge 26.3 需要 Java 25 =====
if (-not $env:JAVA_EXE -or -not (Test-Path -LiteralPath $env:JAVA_EXE)) {
    Write-Host '[错误] 没有找到 java.exe，请把 JDK 25 放到本文件夹的 .\java 目录。' -ForegroundColor Red
    exit 2
}
$__eap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$verText = (& $env:JAVA_EXE -version 2>&1 | ForEach-Object { "$_" }) -join "`n"
$ErrorActionPreference = $__eap
if ($verText -notmatch '"25\.' -and $verText -notmatch 'version 25\.') {
    Write-Host '[错误] 当前找到的 Java 不是 25，无法启动 Minecraft 26.3。' -ForegroundColor Red
    if ($verText) { Write-Host $verText }
    Write-Host ('Java 路径: ' + $env:JAVA_EXE)
    Write-Host '请把 JDK 25（解压版）放到本文件夹的 .\java 目录，或安装 Java 25 后重试。'
    Write-Host '下载地址: https://adoptium.net/temurin/releases/?version=25'
    exit 2
}
Add-Type @"
using System;
using System.Runtime.InteropServices;

public class JobObject {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr CreateJobObject(IntPtr a, string lpName);

    [DllImport("kernel32.dll")]
    public static extern bool SetInformationJobObject(
        IntPtr hJob, int JobObjectInfoClass,
        IntPtr lpJobObjectInfo, uint cbJobObjectInfoLength);

    [DllImport("kernel32.dll")]
    public static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);

    [StructLayout(LayoutKind.Sequential)]
    public struct JOBOBJECT_BASIC_LIMIT_INFORMATION {
        public long PerProcessUserTimeLimit;
        public long PerJobUserTimeLimit;
        public uint LimitFlags;
        public UIntPtr MinimumWorkingSetSize;
        public UIntPtr MaximumWorkingSetSize;
        public uint ActiveProcessLimit;
        public UIntPtr Affinity;
        public uint PriorityClass;
        public uint SchedulingClass;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct IO_COUNTERS {
        public ulong ReadOperationCount;
        public ulong WriteOperationCount;
        public ulong OtherOperationCount;
        public ulong ReadTransferCount;
        public ulong WriteTransferCount;
        public ulong OtherTransferCount;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION {
        public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation;
        public IO_COUNTERS IoInfo;
        public UIntPtr ProcessMemoryLimit;
        public UIntPtr JobMemoryLimit;
        public UIntPtr PeakProcessMemoryUsed;
        public UIntPtr PeakJobMemoryUsed;
    }

    public static IntPtr CreateJob() {
        IntPtr job = CreateJobObject(IntPtr.Zero, null);

        JOBOBJECT_EXTENDED_LIMIT_INFORMATION info =
            new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
        // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000
        info.BasicLimitInformation.LimitFlags = 0x2000;

        int length = Marshal.SizeOf(info);
        IntPtr ptr = Marshal.AllocHGlobal(length);
        Marshal.StructureToPtr(info, ptr, false);
        // JobObjectExtendedLimitInformation = 9
        SetInformationJobObject(job, 9, ptr, (uint)length);
        Marshal.FreeHGlobal(ptr);

        return job;
    }
}
"@

$job = [JobObject]::CreateJob()

$proc = Start-Process `
    -FilePath $env:JAVA_EXE `
    -ArgumentList "@26.3.args" `
    -WorkingDirectory $env:ROOT_DIR `
    -PassThru `
    -NoNewWindow

[JobObject]::AssignProcessToJobObject($job, $proc.Handle) | Out-Null

$proc.WaitForExit()

exit $proc.ExitCode