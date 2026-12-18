#requires -Version 5.1
# 原生 PowerShell 一鍵驗收；不需要 Python、額外模組或系統管理員權限。
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
try {
    if (-not [BitConverter]::IsLittleEndian) { throw '僅支援 little-endian 平台' }
    Import-Module (Join-Path $PSScriptRoot 'powershell/RamDiskSim.psm1') -Force
    . (Join-Path $PSScriptRoot 'powershell/Test-RamDiskSim.ps1')
    function Show-Result([string]$Name, $Disk) {
        $result = Get-RamDiskState $Disk
        Write-Host "${Name}: $($result.State) | $($result.Detail)"
    }
    Show-Result '全零映像' (New-RamDisk 128)
    Show-Result '合成 GPT＋FAT32' (New-GptFat32Fixture)
    $bad = New-RamDisk 128
    Write-RamDisk $bad 127 (New-FilledSector 88)
    Show-Result '未知資料' $bad
    if (Invoke-RamDiskTests) { exit 0 }
    exit 1
}
catch {
    Write-Host "[ERROR] $($_.Exception.Message)"
    exit 1
}
