# =====================================================================
#  资源管理器右键菜单 —— Gyroflow 批量稳定化（安装器）
#
#  双击运行「① 一键安装.bat」即可，无需手动执行本脚本。
#  仅移除右键菜单：本脚本加 -Uninstall 参数。
#  彻底卸载（菜单 + 整个工具目录）：双击「② 一键卸载.bat」，或本脚本加 -UninstallAll 参数。
#
#  注册位置（HKCU，无需管理员权限，不污染系统级菜单）：
#    HKCU\Software\Classes\*\shell\GyroflowBatchStabilize
#    HKCU\Software\Classes\SystemFileAssociations\<ext>\Shell\GyroflowBatchStabilize
#  安装路径全部取自脚本所在目录（$PSScriptRoot），解压到任意位置都能用。
# =====================================================================

param(
    [switch]$Uninstall,
    [switch]$UninstallAll,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$root = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }

$script = Join-Path $root "gyroflow-context.ps1"
$icon   = Join-Path $root "gyroflow-stabilize.ico"
$exe    = Join-Path $root "Gyroflow\Gyroflow.exe"

$exts = @(".mp4", ".mov", ".mxf", ".mkv", ".webm")
$verbKey = "GyroflowBatchStabilize"

function Remove-Verb {
    param($path)
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
}

# 通知资源管理器刷新文件关联，让菜单立即生效（无需重启 explorer）
function Refresh-Shell {
    try {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class _ShellAssocRefresh {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@ -ErrorAction Stop
        # SHCNE_ASSOCCHANGED = 0x08000000, SHCNF_IDLIST = 0x0000
        [_ShellAssocRefresh]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
        return $true
    } catch { return $false }
}

function Install-Verb {
    param($path, $label = "Gyroflow 批量稳定化")
    if ((Test-Path -LiteralPath $path) -and -not $Force) {
        Write-Host ("  已存在（跳过）: {0}" -f $path) -ForegroundColor Yellow
        return
    }
    Remove-Verb $path
    New-Item -Path $path -Force | Out-Null
    New-Item -Path "$path\command" -Force | Out-Null

    Set-ItemProperty -LiteralPath $path -Name "(default)" -Value $label
    if (Test-Path -LiteralPath $icon) { Set-ItemProperty -LiteralPath $path -Name "Icon" -Value "`"$icon`"" }

    # 关键：必须用 powershell.exe 显式执行 .ps1！
    # 直接把 .ps1 路径写进 command，资源管理器会弹“选择应用打开该文件”对话框。
    $psExe = Join-Path $env:WINDIR "System32\WindowsPowerShell\v1.0\powershell.exe"
    if (-not (Test-Path -LiteralPath $psExe)) { $psExe = "powershell.exe" }
    $cmd = '"' + $psExe + '" -NoProfile -ExecutionPolicy Bypass -File "' + $script + '" -Files "%1"'
    New-ItemProperty -LiteralPath "$path\command" -Name "(default)" -Value $cmd -PropertyType String -Force | Out-Null
}

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Gyroflow 右键批量稳定化 - 安装器" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $script)) {
    Write-Host "找不到 gyroflow-context.ps1，请在解压后的工具目录里运行。" -ForegroundColor Red
    exit 1
}
if (-not (Test-Path -LiteralPath $exe)) {
    Write-Host "找不到 Gyroflow\Gyroflow.exe，请确认压缩包完整解压（Gyroflow 文件夹要与本脚本同级）。" -ForegroundColor Red
    exit 1
}

$allFilesKey = "HKCU:\Software\Classes\*\shell\$verbKey"
$extKeys = @()
foreach ($e in $exts) { $extKeys += "HKCU:\Software\Classes\SystemFileAssociations\$e\Shell\$verbKey" }

if ($Uninstall -or $UninstallAll) {
    Remove-Verb $allFilesKey
    foreach ($k in $extKeys) { Remove-Verb $k }
    $null = Refresh-Shell
    Write-Host ""
    Write-Host "已卸载右键菜单。" -ForegroundColor Green
    if ($UninstallAll) {
        # 彻底卸载：当前脚本正位于 $root 内，无法直接删除自身所在目录。
        # 启动一个独立的隐藏 PowerShell 进程，等本进程退出、文件句柄释放后再删目录。
        # 结果写到 %TEMP%\gyroflow_uninstall_result.txt，由 bat 读取并显示给用户。
        $rootEsc = $root -replace "'", "''"
        $resultFile = Join-Path $env:TEMP "gyroflow_uninstall_result.txt"
        $resultEsc = $resultFile -replace "'", "''"
        $cleaner = Join-Path $env:TEMP ("gyroflow_remove_" + [guid]::NewGuid().ToString("N") + ".ps1")
        @"
Set-Location C:\
`$target = '$rootEsc'
`$result = '$resultEsc'
`$ok = `$false
`$errMsg = ''
for (`$i = 0; `$i -lt 40; `$i++) {
    Start-Sleep -Milliseconds 500
    # 先逐项清空目录内容（资源管理器通常只锁目录本身，不锁子文件）
    try {
        Get-ChildItem -LiteralPath `$target -Force -ErrorAction Stop | Remove-Item -Recurse -Force -ErrorAction Stop
    } catch {
        `$errMsg = `$_.Exception.Message
    }
    # 再删除目录本身
    try {
        Remove-Item -LiteralPath `$target -Force -ErrorAction Stop
        `$ok = `$true
        break
    } catch {
        `$errMsg = `$_.Exception.Message
    }
}
if (-not `$ok) {
    cmd /c rd /s /q "`$target" 2>`$null
    if (-not (Test-Path -LiteralPath `$target)) { `$ok = `$true }
}
if (`$ok) {
    "OK: 已删除整个工具文件夹 `$target" | Set-Content -LiteralPath `$result -Encoding UTF8
} else {
    `$empty = (Test-Path -LiteralPath `$target) -and ((@(Get-ChildItem -LiteralPath `$target -Force -ErrorAction SilentlyContinue)).Count -eq 0)
    if (`$empty) {
        "内容已清空，但空文件夹仍被占用：`$target`n请关闭打开该文件夹的资源管理器窗口后，手动删除这个空文件夹即可。" | Set-Content -LiteralPath `$result -Encoding UTF8
    } else {
        "失败: 无法删除 `$target`n原因: `$errMsg`n请先关闭所有打开着该文件夹的窗口（资源管理器 / 播放器），然后重新运行 ② 一键卸载.bat，或手动删除该文件夹。" | Set-Content -LiteralPath `$result -Encoding UTF8
    }
}
try { Remove-Item -LiteralPath `$MyInvocation.MyCommand.Path -Force -ErrorAction SilentlyContinue } catch {}
"@ | Set-Content -LiteralPath $cleaner -Encoding UTF8
        $psExe = Join-Path $env:WINDIR "System32\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path -LiteralPath $psExe)) { $psExe = "powershell.exe" }
        Start-Process -FilePath $psExe -ArgumentList @("-NoProfile","-ExecutionPolicy","Bypass","-WindowStyle","Hidden","-File",$cleaner) | Out-Null
        Write-Host "正在等待文件释放后删除整个工具文件夹：$root" -ForegroundColor Green
    }
    Write-Host ""
    exit 0
}

Install-Verb $allFilesKey
foreach ($k in $extKeys) { Install-Verb $k }

$refreshed = Refresh-Shell
Write-Host ""
Write-Host ("安装完成。支持格式: {0}" -f ($exts -join ", ")) -ForegroundColor Green
Write-Host ("安装位置: {0}" -f $root) -ForegroundColor DarkGray
if ($refreshed) {
    Write-Host "已通知资源管理器刷新，菜单通常立即可用。" -ForegroundColor Green
} else {
    Write-Host "若菜单未立即出现，重启一次文件资源管理器即可。" -ForegroundColor Yellow
}
Write-Host ""
Write-Host "使用方法：" -ForegroundColor Cyan
Write-Host "  1. 在资源管理器里选中一个或多个视频"
Write-Host "  2. 右键 -> 「Gyroflow 批量稳定化」"
Write-Host "  3. 等待进度窗口跑完，成片在原目录，文件名带 _stabilized"
Write-Host ""
Write-Host "注意：请勿删除或移动本工具文件夹，否则右键菜单会失效。" -ForegroundColor Yellow
Write-Host ""
exit 0
