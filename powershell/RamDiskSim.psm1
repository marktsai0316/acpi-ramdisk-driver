#requires -Version 5.1
# 模擬磁碟只存在於本行程自有的 RAM；不開啟裝置、檔案或實體位址。
Set-StrictMode -Version Latest
$script:Sector = 512
$script:MaxSectors = 524288
$script:BasicData = ([guid]'EBD0A0A2-B9E5-4433-87C0-68B6B72699C7').ToByteArray()
$script:ZeroGuid = [byte[]]::new(16)

function Test-IntegerValue($Value) {
    return ($Value -is [sbyte] -or $Value -is [byte] -or
        $Value -is [int16] -or $Value -is [uint16] -or
        $Value -is [int32] -or $Value -is [uint32] -or
        $Value -is [int64] -or $Value -is [uint64])
}

function Assert-RamCondition([bool]$Condition, [string]$Reason) {
    if (-not $Condition) { throw [System.ArgumentException]::new($Reason) }
}

function New-RamDisk($Sectors) {
    Assert-RamCondition ((Test-IntegerValue $Sectors) -and $Sectors -ge 1 -and
        $Sectors -le $script:MaxSectors) '模擬容量須為 1 至 524288 個 512-byte 磁區'
    return [pscustomobject]@{
        Sectors = [int]$Sectors
        Data = [byte[]]::new([int]$Sectors * $script:Sector)
    }
}

function Assert-RamRange($Disk, $Lba, $Count) {
    Assert-RamCondition ((Test-IntegerValue $Lba) -and (Test-IntegerValue $Count) -and
        $Lba -ge 0 -and $Lba -lt $Disk.Sectors -and $Count -ge 1 -and
        $Count -le ($Disk.Sectors - $Lba)) '超出模擬磁碟範圍，或區塊個數不合法'
}

function Read-RamDisk($Disk, $Lba, $Count = 1) {
    Assert-RamRange $Disk $Lba $Count
    $result = [byte[]]::new([int]$Count * $script:Sector)
    [Buffer]::BlockCopy($Disk.Data, [int]$Lba * $script:Sector, $result, 0, $result.Length)
    return ,$result
}

function Write-RamDisk($Disk, $Lba, $Payload) {
    Assert-RamCondition ($Payload -is [byte[]] -and $Payload.Length -gt 0 -and
        ($Payload.Length % $script:Sector) -eq 0) '寫入資料須為非空 byte[]，且長度為磁區大小的整數倍'
    Assert-RamRange $Disk $Lba ([int]($Payload.Length / $script:Sector))
    [Buffer]::BlockCopy($Payload, 0, $Disk.Data, [int]$Lba * $script:Sector, $Payload.Length)
}

function Test-RamDiskZero($Disk) {
    # 每次精確比較 64 KiB；不只看首磁區，也不以雜湊推斷全零。
    $zeros = [byte[]]::new(65536)
    $zeroText = [Convert]::ToBase64String($zeros)
    for ($i = 0; $i -lt $Disk.Data.Length; $i += $zeros.Length) {
        $n = [Math]::Min($zeros.Length, $Disk.Data.Length - $i)
        $expected = if ($n -eq $zeros.Length) { $zeroText } else { [Convert]::ToBase64String($zeros, 0, $n) }
        if ([Convert]::ToBase64String($Disk.Data, $i, $n) -cne $expected) { return $false }
    }
    return $true
}

function Test-ByteRange([byte[]]$A, [int]$OffsetA, [byte[]]$B, [int]$OffsetB, [int]$Length) {
    # Base64 是可逆編碼，使用區分大小寫的比較，不依賴雜湊或陣列參考。
    return ([Convert]::ToBase64String($A, $OffsetA, $Length) -ceq
        [Convert]::ToBase64String($B, $OffsetB, $Length))
}

function Get-U16([byte[]]$Data, [int]$Offset) { return [BitConverter]::ToUInt16($Data, $Offset) }
function Get-U32([byte[]]$Data, [int]$Offset) { return [BitConverter]::ToUInt32($Data, $Offset) }
function Get-U64([byte[]]$Data, [int]$Offset) { return [BitConverter]::ToUInt64($Data, $Offset) }

# IEEE CRC32：以 UInt64 暫存 32-bit 數值，避免 PowerShell 5.1 的有號十六進位及位移問題。
$script:CrcTable = [uint64[]]::new(256)
for ($i = 0; $i -lt 256; $i++) {
    $c = [uint64]$i
    for ($j = 0; $j -lt 8; $j++) {
        if ($c -band 1) { $c = ($c -shr 1) -bxor [uint64]3988292384 }
        else { $c = $c -shr 1 }
    }
    $script:CrcTable[$i] = $c
}

function Get-RamCrc32([byte[]]$Data) {
    $c = [uint64]4294967295
    foreach ($b in $Data) {
        $c = ($c -shr 8) -bxor $script:CrcTable[($c -bxor $b) -band 255]
    }
    return [uint32]($c -bxor [uint64]4294967295)
}

function Read-Gpt($Disk, [bool]$Primary) {
    $final = $Disk.Sectors - 1
    if ($Primary) { $here = 1; $other = $final; $label = '主 GPT' }
    else { $here = $final; $other = 1; $label = '備份 GPT' }
    $raw = Read-RamDisk $Disk $here
    Assert-RamCondition ([Text.Encoding]::ASCII.GetString($raw, 0, 8) -ceq 'EFI PART') "$label 簽章缺失"
    $size = Get-U32 $raw 12
    $checksum = Get-U32 $raw 16
    Assert-RamCondition ((Get-U32 $raw 8) -eq 65536 -and $size -ge 92 -and
        $size -le $script:Sector -and (Get-U32 $raw 20) -eq 0) "$label 版本、長度或保留欄位不支援"
    $header = [byte[]]::new([int]$size)
    [Buffer]::BlockCopy($raw, 0, $header, 0, [int]$size)
    [Array]::Clear($header, 16, 4)
    Assert-RamCondition ((Get-RamCrc32 $header) -eq $checksum) "$label 標頭 CRC 不符"
    $first = Get-U64 $raw 40
    $last = Get-U64 $raw 48
    Assert-RamCondition ((Get-U64 $raw 24) -eq $here -and (Get-U64 $raw 32) -eq $other -and
        -not (Test-ByteRange $raw 56 $script:ZeroGuid 0 16)) "$label 位置或 Disk GUID 不合法"
    Assert-RamCondition ($first -ge 2 -and $first -le $last -and $last -lt $final) "$label 可用磁區範圍錯誤"
    $table = Get-U64 $raw 72
    $count = Get-U32 $raw 80
    $entrySize = Get-U32 $raw 84
    Assert-RamCondition ($entrySize -eq 128 -and $count -ge 128 -and $count -le 4096) "$label 分割表項目格式或數量不支援"
    $nbytes = [int]$count * 128
    $span = [int][Math]::Ceiling($nbytes / 512.0)
    # 先限制 LBA 再減法，避免不可信 UInt64 值造成加法溢位。
    if ($Primary) { $valid = $table -ge 2 -and $table -le $first -and $span -le ($first - $table) }
    else { $valid = $table -gt $last -and $table -le $final -and $span -le ($final - $table) }
    Assert-RamCondition $valid "$label 分割表位置錯誤"
    $sectors = Read-RamDisk $Disk $table $span
    $entries = [byte[]]::new($nbytes)
    [Buffer]::BlockCopy($sectors, 0, $entries, 0, $nbytes)
    Assert-RamCondition ((Get-RamCrc32 $entries) -eq (Get-U32 $raw 88)) "$label 分割表 CRC 不符"
    $id = [byte[]]::new(16)
    [Buffer]::BlockCopy($raw, 56, $id, 0, 16)
    return [pscustomobject]@{ First = $first; Last = $last; Id = $id; Count = $count; Entries = $entries }
}

function Assert-Fat32($Disk, [int]$Start, [int]$Length) {
    $boot = Read-RamDisk $Disk $Start
    Assert-RamCondition ($boot[510] -eq 0x55 -and $boot[511] -eq 0xaa -and
        ($boot[0] -eq 0xe9 -or ($boot[0] -eq 0xeb -and $boot[2] -eq 0x90))) 'FAT 開機磁區格式不符'
    $spc = $boot[13]
    $reserved = Get-U16 $boot 14
    $copies = $boot[16]
    $media = $boot[21]
    $total = Get-U32 $boot 32
    $fat = Get-U32 $boot 36
    $flags = Get-U16 $boot 40
    $root = Get-U32 $boot 44
    $fsinfo = Get-U16 $boot 48
    $backup = Get-U16 $boot 50
    Assert-RamCondition ((Get-U16 $boot 11) -eq 512 -and $spc -in @(1,2,4,8,16,32,64,128) -and
        $copies -in @(1,2) -and $reserved -gt 0 -and (Get-U16 $boot 17) -eq 0 -and
        (Get-U16 $boot 19) -eq 0 -and (Get-U16 $boot 22) -eq 0 -and
        (Get-U16 $boot 42) -eq 0 -and ($media -eq 0xf0 -or $media -ge 0xf8)) 'FAT32 BPB 基本欄位不符'
    $dataStart = [long]$reserved + [long]$copies * [long]$fat
    Assert-RamCondition ($fat -gt 0 -and $dataStart -lt $total -and $total -le $Length) 'FAT32 宣告大小越界'
    $clusters = [long][Math]::Floor(($total - $dataStart) / [double]$spc)
    Assert-RamCondition ($clusters -ge 65525 -and $clusters -le 0x0fffffee -and
        ([long]$fat * 128) -ge ($clusters + 2)) '叢集數或 FAT 大小不符合 FAT32'
    Assert-RamCondition ($root -ge 2 -and $root -lt ($clusters + 2)) 'FAT32 根目錄叢集越界'
    Assert-RamCondition ($fsinfo -gt 0 -and $fsinfo -lt $reserved -and $backup -gt 0 -and
        $backup -lt $reserved -and $fsinfo -ne $backup) 'FAT32 FSInfo 或備份開機磁區位置不支援'
    $info = Read-RamDisk $Disk ($Start + $fsinfo)
    Assert-RamCondition ((Get-U32 $info 0) -eq 0x41615252 -and (Get-U32 $info 484) -eq 0x61417272 -and
        (Get-U32 $info 508) -eq [uint32]2857697280) 'FAT32 FSInfo 簽章不符'
    $altBoot = Read-RamDisk $Disk ($Start + $backup)
    Assert-RamCondition ((Test-ByteRange $altBoot 11 $boot 11 79) -and
        (Test-ByteRange $altBoot 510 $boot 510 2)) 'FAT32 備份開機磁區不符'
    if ($flags -band 0x80) { $active = $flags -band 15; $indices = @($active) }
    else { $active = 0; $indices = @(0..($copies - 1)) }
    Assert-RamCondition ($active -lt $copies) 'FAT32 啟用中的 FAT 編號越界'
    $expectedRoot = $null
    foreach ($copy in $indices) {
        $fatStart = $Start + $reserved + $copy * $fat
        $raw = Read-RamDisk $Disk $fatStart
        Assert-RamCondition (((Get-U32 $raw 0) -band 0x0fffffff) -eq (0x0fffff00 -bor $media) -and
            ((Get-U32 $raw 4) -band 0x03ffffff) -eq 0x03ffffff) 'FAT32 保留項目不符'
        $rootOffset = [long]$root * 4
        $sector = [int][Math]::Floor($rootOffset / 512.0)
        $offset = [int]($rootOffset % 512)
        $raw = Read-RamDisk $Disk ($fatStart + $sector)
        $value = (Get-U32 $raw $offset) -band 0x0fffffff
        Assert-RamCondition (($value -ge 2 -and $value -lt ($clusters + 2)) -or
            $value -ge 0x0ffffff8) 'FAT32 根目錄鏈起點無效'
        if ($null -ne $expectedRoot) {
            Assert-RamCondition ($value -eq $expectedRoot) 'FAT32 鏡像的根目錄項目不一致'
        }
        $expectedRoot = $value
    }
}

function Get-RamDiskState($Disk) {
    if (Test-RamDiskZero $Disk) {
        return [pscustomobject]@{ State = 'UNINITIALIZED'; Detail = '程式自有的模擬映像全為零；不執行格式化' }
    }
    try {
        $mbr = Read-RamDisk $Disk 0
        Assert-RamCondition ($mbr[510] -eq 0x55 -and $mbr[511] -eq 0xaa -and
            $mbr[450] -eq 0xee -and (Get-U32 $mbr 454) -eq 1 -and
            (Get-U32 $mbr 458) -eq ($Disk.Sectors - 1) -and
            (Test-ByteRange $mbr 462 ([byte[]]::new(48)) 0 48)) '不是支援的 Protective MBR'
        $primary = Read-Gpt $Disk $true
        $backup = Read-Gpt $Disk $false
        Assert-RamCondition ($primary.First -eq $backup.First -and $primary.Last -eq $backup.Last -and
            $primary.Count -eq $backup.Count -and (Test-ByteRange $primary.Id 0 $backup.Id 0 16) -and
            (Test-ByteRange $primary.Entries 0 $backup.Entries 0 $primary.Entries.Length)) '主 GPT 與備份 GPT 不一致'
        $used = 0
        $entry = 0
        for ($i = 0; $i -lt $primary.Entries.Length; $i += 128) {
            if (-not (Test-ByteRange $primary.Entries $i $script:ZeroGuid 0 16)) { $used++; $entry = $i }
        }
        Assert-RamCondition ($used -eq 1 -and (Test-ByteRange $primary.Entries $entry $script:BasicData 0 16)) '原型只識別單一 Microsoft Basic Data 分割區'
        $first = Get-U64 $primary.Entries ($entry + 32)
        $last = Get-U64 $primary.Entries ($entry + 40)
        Assert-RamCondition (-not (Test-ByteRange $primary.Entries ($entry + 16) $script:ZeroGuid 0 16) -and
            $first -ge $primary.First -and $first -le $last -and $last -le $primary.Last) '分割區位址或 GUID 不合法'
        Assert-Fat32 $Disk ([int]$first) ([int]($last - $first + 1))
        return [pscustomobject]@{ State = 'VALID_GPT_FAT32'; Detail = '通過 GPT 與 FAT32 結構檢查；並非完整檔案系統健檢' }
    }
    catch [System.ArgumentException] {
        return [pscustomobject]@{ State = 'UNKNOWN_OR_DAMAGED'; Detail = $_.Exception.Message }
    }
}

Export-ModuleMember -Function New-RamDisk, Read-RamDisk, Write-RamDisk, Test-RamDiskZero, Get-RamDiskState, Get-RamCrc32
