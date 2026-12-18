# Windows VM 驗收：使用本次冷開機的 WinDbg 日誌，不靠舊日誌或只有裝置存在。
param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("Good","BadMarker","NoTable")][string]$Mode,
    [Parameter(Mandatory=$true)][string]$BootLog
)
$ErrorActionPreference = "Stop"
$log = Get-Content -LiteralPath $BootLog -Raw
if ([string]::IsNullOrWhiteSpace($log)) { throw "WinDbg 日誌為空" }
$probe = @(Get-PnpDevice -PresentOnly | Where-Object InstanceId -like 'ACPI\RDL0001\*')
$lines = @($log -split '\r?\n' | Where-Object { $_ -match '^RDMARK: ' })
if ($Mode -eq 'NoTable') {
    if ($probe.Count -ne 0 -or $lines.Count -ne 0) { throw "無 SSDT 組不應有裝置或探針日誌" }
} else {
    if ($probe.Count -ne 1) { throw "應恰有一個 ACPI\RDL0001 裝置" }
    $service = (Get-PnpDeviceProperty -InstanceId $probe[0].InstanceId -KeyName 'DEVPKEY_Device_Service').Data
    if ($service -ne 'RamMarker') { throw "裝置未綁定 RamMarker" }
    $problem = (Get-PnpDeviceProperty -InstanceId $probe[0].InstanceId -KeyName 'DEVPKEY_Device_ProblemCode').Data
    if ($Mode -eq 'Good') {
        if ($null -eq $problem -or $problem -ne 0 -or
            -not ($lines -match '^RDMARK: PASS marker matched \(0x00000000\)$') -or
            ($lines -match '^RDMARK: (reject|map failed)')) { throw "有效 marker 或 PnP 啟動未通過" }
    } else {
        if ($null -eq $problem -or $problem -eq 0 -or
            -not ($lines -match '^RDMARK: reject marker mismatch \(0xC000003E\)$') -or
            ($lines -match '^RDMARK: PASS')) { throw "損壞 marker 未被明確拒絕" }
    }
}
[pscustomobject]@{ Mode=$Mode; Result='PASS'; DeviceCount=$probe.Count; ProbeLog=$lines } |
    ConvertTo-Json -Depth 3
