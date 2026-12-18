# 合成樣本與測試：不讀寫外部映像或真實磁碟。
Set-StrictMode -Version Latest
$script:FixtureSectors = 131072
$script:FixtureStart = 2048
$script:FixtureLast = $script:FixtureSectors - 34
$script:FixtureFat = 1024
$script:FixtureReserved = 32

function Set-Bytes([byte[]]$Buffer, [int]$Offset, [byte[]]$Value) {
    [System.Buffer]::BlockCopy($Value, 0, $Buffer, $Offset, $Value.Length)
}
function Set-U16([byte[]]$Buffer, [int]$Offset, [uint16]$Value) { Set-Bytes $Buffer $Offset ([BitConverter]::GetBytes($Value)) }
function Set-U32([byte[]]$Buffer, [int]$Offset, [uint32]$Value) { Set-Bytes $Buffer $Offset ([BitConverter]::GetBytes($Value)) }
function Set-U64([byte[]]$Buffer, [int]$Offset, [uint64]$Value) { Set-Bytes $Buffer $Offset ([BitConverter]::GetBytes($Value)) }

function New-GptHeader([uint64]$Here, [uint64]$Alternate, [uint64]$Table, [byte[]]$Entries) {
    $sector = [byte[]]::new(512)
    Set-Bytes $sector 0 ([Text.Encoding]::ASCII.GetBytes('EFI PART'))
    Set-U32 $sector 8 65536
    Set-U32 $sector 12 92
    Set-U64 $sector 24 $Here
    Set-U64 $sector 32 $Alternate
    Set-U64 $sector 40 34
    Set-U64 $sector 48 $script:FixtureLast
    Set-Bytes $sector 56 (([guid]'f8e191bb-0158-400a-a18e-5968cd149811').ToByteArray())
    Set-U64 $sector 72 $Table
    Set-U32 $sector 80 128
    Set-U32 $sector 84 128
    Set-U32 $sector 88 (Get-RamCrc32 $Entries)
    $header = [byte[]]::new(92)
    [System.Buffer]::BlockCopy($sector, 0, $header, 0, 92)
    Set-U32 $sector 16 (Get-RamCrc32 $header)
    return ,$sector
}

function New-GptFat32Fixture {
    $disk = New-RamDisk $script:FixtureSectors
    $mbr = [byte[]]::new(512)
    $mbr[448] = 2
    $mbr[450] = 0xee
    $mbr[451] = $mbr[452] = $mbr[453] = 0xff
    Set-U32 $mbr 454 1
    Set-U32 $mbr 458 ($script:FixtureSectors - 1)
    $mbr[510] = 0x55; $mbr[511] = 0xaa
    Write-RamDisk $disk 0 $mbr

    $entries = [byte[]]::new(128 * 128)
    Set-Bytes $entries 0 (([guid]'ebd0a0a2-b9e5-4433-87c0-68b6b72699c7').ToByteArray())
    Set-Bytes $entries 16 (([guid]'f8e191bb-0158-400a-a18e-5968cd149812').ToByteArray())
    Set-U64 $entries 32 $script:FixtureStart
    Set-U64 $entries 40 $script:FixtureLast
    Set-Bytes $entries 56 ([Text.Encoding]::Unicode.GetBytes('RAMDISK'))
    Write-GptTables $disk $entries

    $boot = [byte[]]::new(512)
    $boot[0] = 0xeb; $boot[1] = 0x58; $boot[2] = 0x90
    Set-Bytes $boot 3 ([Text.Encoding]::ASCII.GetBytes('MSWIN4.1'))
    Set-U16 $boot 11 512
    $boot[13] = 1
    Set-U16 $boot 14 $script:FixtureReserved
    $boot[16] = 2; $boot[21] = 0xf8
    Set-U16 $boot 24 63
    Set-U16 $boot 26 255
    Set-U32 $boot 28 $script:FixtureStart
    Set-U32 $boot 32 ($script:FixtureLast - $script:FixtureStart + 1)
    Set-U32 $boot 36 $script:FixtureFat
    Set-U32 $boot 44 2
    Set-U16 $boot 48 1
    Set-U16 $boot 50 6
    $boot[64] = 0x80; $boot[66] = 0x29
    Set-U32 $boot 67 0x12345678
    Set-Bytes $boot 71 ([Text.Encoding]::ASCII.GetBytes('NO NAME    '))
    Set-Bytes $boot 82 ([Text.Encoding]::ASCII.GetBytes('FAT32   '))
    $boot[510] = 0x55; $boot[511] = 0xaa
    Write-RamDisk $disk $script:FixtureStart $boot
    Write-RamDisk $disk ($script:FixtureStart + 6) $boot

    $info = [byte[]]::new(512)
    Set-U32 $info 0 0x41615252
    Set-U32 $info 484 0x61417272
    Set-U32 $info 488 ([uint32]::MaxValue)
    Set-U32 $info 492 ([uint32]::MaxValue)
    Set-U32 $info 508 ([uint32]2857697280)
    Write-RamDisk $disk ($script:FixtureStart + 1) $info
    Write-RamDisk $disk ($script:FixtureStart + 7) $info

    $fat = [byte[]]::new(512)
    Set-U32 $fat 0 0x0ffffff8
    Set-U32 $fat 4 0x0fffffff
    Set-U32 $fat 8 0x0fffffff
    Write-RamDisk $disk ($script:FixtureStart + $script:FixtureReserved) $fat
    Write-RamDisk $disk ($script:FixtureStart + $script:FixtureReserved + $script:FixtureFat) $fat
    return $disk
}

function Write-GptTables($Disk, [byte[]]$Entries) {
    $end = $script:FixtureSectors - 1
    $backupTable = $script:FixtureSectors - 33
    Write-RamDisk $Disk 1 (New-GptHeader 1 $end 2 $Entries)
    Write-RamDisk $Disk 2 $Entries
    Write-RamDisk $Disk $backupTable $Entries
    Write-RamDisk $Disk $end (New-GptHeader $end 1 $backupTable $Entries)
}

function New-FilledSector([byte]$Value) {
    $bytes = [byte[]]::new(512)
    for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = $Value }
    return ,$bytes
}

function Assert-Test([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "Assertion failed: $Message" }
}
function Assert-BytesEqual([byte[]]$Actual, [byte[]]$Expected) {
    Assert-Test ($Actual.Length -eq $Expected.Length -and
        [Convert]::ToBase64String($Actual) -ceq [Convert]::ToBase64String($Expected)) 'byte[] mismatch'
}
function Assert-State($Disk, [string]$Expected) {
    $result = Get-RamDiskState $Disk
    Assert-Test ($result.State -ceq $Expected) "expected $Expected; got $($result.State): $($result.Detail)"
}
function Assert-Rejected([scriptblock]$Action) {
    $rejected = $false
    try { & $Action | Out-Null }
    catch [System.ArgumentException] { $rejected = $true }
    Assert-Test $rejected 'invalid input was not rejected'
}
function Get-DiskDigest($Disk) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return [Convert]::ToBase64String($sha.ComputeHash($Disk.Data)) }
    finally { $sha.Dispose() }
}
function Invoke-Test([string]$Name, [scriptblock]$Test) {
    try { & $Test; $script:Passed++; Write-Host "[PASS] $Name" }
    catch { $script:Failed++; Write-Host "[FAIL] ${Name}: $($_.Exception.Message)" }
}

function Invoke-RamDiskTests {
    $script:Passed = 0; $script:Failed = 0

    Invoke-Test 'crc32_known_vector' {
        Assert-Test ((Get-RamCrc32 ([Text.Encoding]::ASCII.GetBytes('123456789'))) -eq
            [uint32]3421780262) 'CRC32 known vector'
    }
    Invoke-Test 'read_write_first_middle_last' {
        $disk = New-RamDisk 5
        $a = New-FilledSector 65; $b = New-FilledSector 66
        $c = New-FilledSector 67; $d = New-FilledSector 68
        Write-RamDisk $disk 0 $a
        Write-RamDisk $disk 2 ([byte[]]($b + $c))
        Write-RamDisk $disk 4 $d
        Assert-BytesEqual (Read-RamDisk $disk 0 5) ([byte[]]($a + [byte[]]::new(512) + $b + $c + $d))
        $copy = Read-RamDisk $disk 0
        $copy[0] = 0
        Assert-BytesEqual (Read-RamDisk $disk 0) $a
    }
    Invoke-Test 'reject_without_mutation' {
        $disk = New-RamDisk 4
        Write-RamDisk $disk 3 (New-FilledSector 90)
        $before = Read-RamDisk $disk 0 4
        foreach ($case in @(@(-1,1),@(0,0),@(0,-1),@(4,1),@(3,2),@([uint64]::MaxValue,1),@(0,[uint64]::MaxValue),@($true,1),@(0,$true),@(1.5,1))) {
            Assert-Rejected { Read-RamDisk $disk $case[0] $case[1] }
        }
        foreach ($case in @(@(-1,([byte[]]::new(512))),@(4,([byte[]]::new(512))),@(3,([byte[]]::new(1024))),@([uint64]::MaxValue,([byte[]]::new(512))),@(0,([byte[]]::new(0))),@(0,([byte[]]@(88))),@(0,([object[]]::new(512))))) {
            Assert-Rejected { Write-RamDisk $disk $case[0] $case[1] }
            Assert-BytesEqual (Read-RamDisk $disk 0 4) $before
        }
    }
    Invoke-Test 'reject_invalid_capacity' {
        foreach ($capacity in @(0,-1,[uint64]::MaxValue,$true,524289,1.5)) {
            Assert-Rejected { New-RamDisk $capacity }
        }
    }
    Invoke-Test 'blank_remains_blank' {
        $disk = New-RamDisk 128
        Assert-State $disk 'UNINITIALIZED'
        Assert-Test (Test-RamDiskZero $disk) 'blank disk changed'
    }
    Invoke-Test 'nonzero_last_sector_is_not_blank' {
        $disk = New-RamDisk 128
        $raw = [byte[]]::new(512); $raw[511] = 88
        Write-RamDisk $disk 127 $raw
        Assert-State $disk 'UNKNOWN_OR_DAMAGED'
        Assert-BytesEqual (Read-RamDisk $disk 127) $raw
    }
    Invoke-Test 'protective_mbr_alone_is_not_enough' {
        $disk = New-RamDisk 2
        $mbr = [byte[]]::new(512)
        $mbr[450] = 0xee; $mbr[510] = 0x55; $mbr[511] = 0xaa
        Set-U32 $mbr 454 1
        Set-U32 $mbr 458 1
        Write-RamDisk $disk 0 $mbr
        Assert-State $disk 'UNKNOWN_OR_DAMAGED'
    }
    Invoke-Test 'valid_and_readonly' {
        $disk = New-GptFat32Fixture
        $before = Get-DiskDigest $disk
        Assert-State $disk 'VALID_GPT_FAT32'
        Assert-Test ((Get-DiskDigest $disk) -ceq $before) 'classification modified disk'
    }
    Invoke-Test 'gpt_bad_crc_and_backup' {
        foreach ($case in @(@(1,16),@(2,24),@(($script:FixtureSectors - 33),40),@(($script:FixtureSectors - 1),0))) {
            $disk = New-GptFat32Fixture
            $raw = Read-RamDisk $disk $case[0]
            $raw[$case[1]] = $raw[$case[1]] -bxor 1
            Write-RamDisk $disk $case[0] $raw
            Assert-State $disk 'UNKNOWN_OR_DAMAGED'
            Assert-BytesEqual (Read-RamDisk $disk $case[0]) $raw
            $disk = $null
        }
    }
    Invoke-Test 'valid_crc_cannot_hide_out_of_range_partition' {
        $disk = New-GptFat32Fixture
        $entries = Read-RamDisk $disk 2 32
        Set-U64 $entries 40 ([uint64]::MaxValue)
        Write-GptTables $disk $entries
        $result = Get-RamDiskState $disk
        Assert-Test ($result.State -eq 'UNKNOWN_OR_DAMAGED' -and $result.Detail.Contains('分割區位址')) $result.Detail
    }
    Invoke-Test 'fat_metadata_is_checked' {
        foreach ($case in @(@($script:FixtureStart,13),@(($script:FixtureStart + 1),0),@(($script:FixtureStart + 6),13),@(($script:FixtureStart + $script:FixtureReserved),8),@(($script:FixtureStart + $script:FixtureReserved + $script:FixtureFat),8))) {
            $disk = New-GptFat32Fixture
            $raw = Read-RamDisk $disk $case[0]
            $raw[$case[1]] = $raw[$case[1]] -bxor 0xff
            Write-RamDisk $disk $case[0] $raw
            Assert-State $disk 'UNKNOWN_OR_DAMAGED'
            $disk = $null
        }
    }
    Invoke-Test 'fat_size_cannot_escape_partition' {
        $disk = New-GptFat32Fixture
        foreach ($lba in @($script:FixtureStart,($script:FixtureStart + 6))) {
            $raw = Read-RamDisk $disk $lba
            Set-U32 $raw 32 ([uint32]::MaxValue)
            Write-RamDisk $disk $lba $raw
        }
        $result = Get-RamDiskState $disk
        Assert-Test ($result.State -eq 'UNKNOWN_OR_DAMAGED' -and $result.Detail.Contains('宣告大小越界')) $result.Detail
    }

    Write-Host "Tests: $($script:Passed + $script:Failed), passed: $script:Passed, failed: $script:Failed"
    return ($script:Failed -eq 0)
}
