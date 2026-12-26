# Minecraft 26.3 垃圾清理脚本（只清理白名单内的运行垃圾，不碰存档/模组/配置/光影）
$ErrorActionPreference = 'Stop'

$root = $env:ROOT
if ([string]::IsNullOrWhiteSpace($root)) { Write-Host '[错误] 未取得脚本所在目录。' -ForegroundColor Red; exit 1 }
$root = [IO.Path]::GetFullPath($root).TrimEnd('\')
# 拒绝空路径、盘符根目录等异常目录
if ($root -notmatch '^[A-Za-z]:\\.+') { Write-Host "[错误] 目录无效: $root" -ForegroundColor Red; exit 1 }
$marker = Join-Path $root '.minecraft\versions\26.3\26.3.json'
if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) { Write-Host "[错误] 这里不是正确的启动目录: $root" -ForegroundColor Red; exit 1 }

$sep = [IO.Path]::DirectorySeparatorChar
function Resolve-Target([string]$rel) {
    if ([string]::IsNullOrWhiteSpace($rel)) { return $null }
    $full = [IO.Path]::GetFullPath((Join-Path $root $rel))
    $prefix = $root + $sep
    if (-not $full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { return $null }
    return $full
}
function Get-SizeOf([string]$p) {
    if (Test-Path -LiteralPath $p -PathType Container) {
        $f = Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue
        if ($f) { return [double](($f | Measure-Object Length -Sum).Sum) }
    } elseif (Test-Path -LiteralPath $p -PathType Leaf) {
        return [double](Get-Item -LiteralPath $p -Force).Length
    }
    return 0
}

$dirTargets = @('config','local','logs','crash-reports','.minecraft\logs','.minecraft\crash-reports','.minecraft\.cache','.minecraft\local','.minecraft\versions\26.3\logs','.minecraft\versions\26.3\crash-reports')
$filePatterns = @('ops.json','hs_err_pid*.log','replay_pid*.log','*.heapdump')

Write-Host '============================================================'
Write-Host '  Minecraft 26.3 垃圾清理'
Write-Host "  目录: $root"
Write-Host '============================================================'
Write-Host ''
Write-Host '将清理以下内容（都是每次启动会自动重新生成的运行垃圾）:'
Write-Host '  [根目录] logs、config、local、crash-reports、ops.json、崩溃堆栈文件'
Write-Host '  [.minecraft] logs、crash-reports、.cache、local'
Write-Host '  [版本目录] versions\26.3\logs、versions\26.3\crash-reports'
Write-Host '  [其他] shaderpacks 里的 __pycache__、hs_err_pid*.log、replay_pid*.log、*.heapdump'
Write-Host ''
Write-Host '不会动: saves 存档、mods 模组、.minecraft\config 设置、options.txt、'
Write-Host '        resourcepacks、shaderpacks 光影包、libraries、assets、versions、'
Write-Host '        java、26.3.args、launch_job.ps1、一键启动.bat'
Write-Host ''

# 统计可释放空间
$total = 0
foreach ($rel in $dirTargets) { $p = Resolve-Target $rel; if ($p) { $total += Get-SizeOf $p } }
$fileMatches = @()
foreach ($base in @($root, (Join-Path $root '.minecraft'))) {
    foreach ($pat in $filePatterns) {
        $fileMatches += @(Get-ChildItem -LiteralPath $base -Filter $pat -File -Force -ErrorAction SilentlyContinue)
    }
}
foreach ($f in $fileMatches) { $total += $f.Length }
$shaderDir = Resolve-Target '.minecraft\shaderpacks'
$pyDirs = @()
if ($shaderDir -and (Test-Path -LiteralPath $shaderDir -PathType Container)) {
    $pyDirs = @(Get-ChildItem -LiteralPath $shaderDir -Recurse -Directory -Filter '__pycache__' -Force -ErrorAction SilentlyContinue)
}
foreach ($d in $pyDirs) { $total += Get-SizeOf $d.FullName }
Write-Host ('预计可释放空间: {0:N2} MB' -f ($total / 1MB))
Write-Host ''

$ans = Read-Host '请先退出游戏。确认清理请输入 Y 再回车（直接回车取消）'
if ($null -eq $ans -or $ans.Trim() -ne 'Y') { Write-Host '已取消，未删除任何文件。'; exit 0 }

Write-Host ''
Write-Host '正在清理...'
foreach ($rel in $dirTargets) {
    $p = Resolve-Target $rel
    if ($p -and (Test-Path -LiteralPath $p)) {
        Write-Host "  删除目录  $rel"
        Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
    }
}
foreach ($f in $fileMatches) {
    if (Test-Path -LiteralPath $f.FullName -PathType Leaf) {
        Write-Host ('  删除文件  ' + $f.FullName.Substring($root.Length + 1))
        Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
    }
}
foreach ($d in $pyDirs) {
    if (Test-Path -LiteralPath $d.FullName) {
        Write-Host ('  删除缓存  ' + $d.FullName.Substring($root.Length + 1))
        Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$left = 0
foreach ($rel in $dirTargets) { $p = Resolve-Target $rel; if ($p) { $left += Get-SizeOf $p } }
Write-Host ''
Write-Host '============================================================'
if ($left -lt 1) { Write-Host '  清理完成，垃圾已清空。' -ForegroundColor Green }
else { Write-Host ('  清理完成，但还有 {0:N2} MB 未能删除（可能有文件被占用，请先退出游戏后重试）。' -f ($left / 1MB)) -ForegroundColor Yellow }
Write-Host '============================================================'
exit 0