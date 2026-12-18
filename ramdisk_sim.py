"""唯讀辨識 GPT/FAT32；區塊讀寫只對本行程自有的模擬 RAM 生效。"""

from dataclasses import dataclass
from enum import Enum
from struct import unpack_from
from uuid import UUID
from zlib import crc32

SECTOR = 512
MAX_SECTORS = 256 * 1024 * 1024 // SECTOR
BASIC_DATA = UUID("EBD0A0A2-B9E5-4433-87C0-68B6B72699C7").bytes_le
ZERO_GUID = bytes(16)


class RamDisk:
    def __init__(self, sectors: int):
        if type(sectors) is not int or not 1 <= sectors <= MAX_SECTORS:
            raise ValueError("模擬容量須為 1 至 524288 個 512-byte 磁區")
        self._data = bytearray(sectors * SECTOR)

    @property
    def sectors(self) -> int:
        return len(self._data) // SECTOR

    def _range(self, lba: int, count: int) -> slice:
        if (type(lba) is not int or type(count) is not int or
                not 0 <= lba < self.sectors or not 1 <= count <= self.sectors - lba):
            raise ValueError("超出模擬磁碟範圍，或區塊個數不合法")
        return slice(lba * SECTOR, (lba + count) * SECTOR)

    def read(self, lba: int, count: int = 1) -> bytes:
        return bytes(memoryview(self._data)[self._range(lba, count)])

    def write(self, lba: int, payload: bytes) -> None:
        if type(payload) is not bytes or not payload or len(payload) % SECTOR:
            raise ValueError("寫入資料須為非空 bytes，且長度為磁區大小的整數倍")
        self._data[self._range(lba, len(payload) // SECTOR)] = payload

    def is_zero(self) -> bool:
        # 全區確認，不把零值首磁區誤判成空白映像。
        return self._data.count(0) == len(self._data)


class State(str, Enum):
    UNINITIALIZED = "UNINITIALIZED"
    VALID_GPT_FAT32 = "VALID_GPT_FAT32"
    UNKNOWN_OR_DAMAGED = "UNKNOWN_OR_DAMAGED"


@dataclass(frozen=True)
class Result:
    state: State
    detail: str


@dataclass(frozen=True)
class Gpt:
    first: int
    last: int
    disk_id: bytes
    count: int
    entries: bytes


def require(condition: bool, reason: str) -> None:
    if not condition:
        raise ValueError(reason)


def read_gpt(disk: RamDisk, primary: bool) -> Gpt:
    final = disk.sectors - 1
    here, other = (1, final) if primary else (final, 1)
    label = "主 GPT" if primary else "備份 GPT"
    raw = disk.read(here)
    require(raw[:8] == b"EFI PART", f"{label} 簽章缺失")
    rev, size, checksum, reserved = unpack_from("<4I", raw, 8)
    require(rev == 0x10000 and 92 <= size <= SECTOR and reserved == 0,
            f"{label} 版本、長度或保留欄位不支援")
    require(crc32(raw[:16] + bytes(4) + raw[20:size]) == checksum,
            f"{label} 標頭 CRC 不符")
    current, alternate, first, last = unpack_from("<4Q", raw, 24)
    disk_id = raw[56:72]
    require(current == here and alternate == other and disk_id != ZERO_GUID,
            f"{label} 位置或 Disk GUID 不合法")
    require(2 <= first <= last < final, f"{label} 可用磁區範圍錯誤")
    table, count, entry_size, table_crc = unpack_from("<Q3I", raw, 72)
    # 原型固定 128-byte 項目；限制表格大小，不依不可信欄位配置大緩衝區。
    require(entry_size == 128 and 128 <= count <= 4096,
            f"{label} 分割表項目格式或數量不支援")
    nbytes = count * entry_size
    span = (nbytes + SECTOR - 1) // SECTOR
    require((2 <= table and table + span <= first) if primary
            else (last < table and table + span <= final),
            f"{label} 分割表位置錯誤")
    entries = disk.read(table, span)[:nbytes]
    require(crc32(entries) == table_crc, f"{label} 分割表 CRC 不符")
    return Gpt(first, last, disk_id, count, entries)


def check_fat32(disk: RamDisk, start: int, length: int) -> None:
    boot = disk.read(start)
    require(boot[510:512] == b"\x55\xaa" and (boot[0] == 0xe9 or
            (boot[0] == 0xeb and boot[2] == 0x90)), "FAT 開機磁區格式不符")
    bps, spc, reserved, copies, root16, total16, media, fatsz16 = unpack_from(
        "<HBHBHHBH", boot, 11)
    total, fat, flags, version, root, fsinfo, backup = unpack_from("<IIHHIHH", boot, 32)
    require(bps == SECTOR and spc in (1, 2, 4, 8, 16, 32, 64, 128) and
            copies in (1, 2) and reserved > 0 and root16 == total16 == fatsz16 == 0
            and version == 0 and media in (0xf0, *range(0xf8, 0x100)),
            "FAT32 BPB 基本欄位不符")
    data_start = reserved + copies * fat
    require(fat > 0 and data_start < total <= length, "FAT32 宣告大小越界")
    clusters = (total - data_start) // spc
    require(65525 <= clusters <= 0x0fffffee and fat * SECTOR // 4 >= clusters + 2,
            "叢集數或 FAT 大小不符合 FAT32")
    require(2 <= root < clusters + 2, "FAT32 根目錄叢集越界")
    require(0 < fsinfo < reserved and 0 < backup < reserved and fsinfo != backup,
            "FAT32 FSInfo 或備份開機磁區位置不支援")
    info = disk.read(start + fsinfo)
    require(info[:4] == b"RRaA" and info[484:488] == b"rrAa" and
            info[508:512] == b"\0\0\x55\xaa", "FAT32 FSInfo 簽章不符")
    alt_boot = disk.read(start + backup)
    require(alt_boot[11:90] == boot[11:90] and alt_boot[510:] == boot[510:],
            "FAT32 備份開機磁區不符")
    active = flags & 15 if flags & 0x80 else 0
    require(active < copies, "FAT32 啟用中的 FAT 編號越界")
    indices = range(copies) if not flags & 0x80 else (active,)
    root_values = []
    for copy in indices:
        fat_start = start + reserved + copy * fat
        f0, f1 = unpack_from("<II", disk.read(fat_start))
        require((f0 & 0x0fffffff) == (0x0fffff00 | media) and
                (f1 & 0x03ffffff) == 0x03ffffff, "FAT32 保留項目不符")
        sector, offset = divmod(root * 4, SECTOR)
        value = unpack_from("<I", disk.read(fat_start + sector), offset)[0] & 0x0fffffff
        require(2 <= value < clusters + 2 or value >= 0x0ffffff8,
                "FAT32 根目錄鏈起點無效")
        root_values.append(value)
    require(len(set(root_values)) == 1, "FAT32 鏡像的根目錄項目不一致")


def classify(disk: RamDisk) -> Result:
    if disk.is_zero():
        return Result(State.UNINITIALIZED, "程式自有的模擬映像全為零；不執行格式化")
    try:
        mbr = disk.read(0)
        require(mbr[510:] == b"\x55\xaa" and mbr[450] == 0xee and
                unpack_from("<II", mbr, 454) == (1, disk.sectors - 1) and
                mbr[462:510] == bytes(48), "不是支援的 Protective MBR")
        primary, backup = read_gpt(disk, True), read_gpt(disk, False)
        require(primary == backup, "主 GPT 與備份 GPT 不一致")
        entries = [primary.entries[i:i + 128] for i in range(0, len(primary.entries), 128)
                   if primary.entries[i:i + 16] != ZERO_GUID]
        require(len(entries) == 1 and entries[0][:16] == BASIC_DATA,
                "原型只識別單一 Microsoft Basic Data 分割區")
        first, last = unpack_from("<QQ", entries[0], 32)
        require(entries[0][16:32] != ZERO_GUID and
                primary.first <= first <= last <= primary.last, "分割區位址或 GUID 不合法")
        check_fat32(disk, first, last - first + 1)
        return Result(State.VALID_GPT_FAT32, "通過 GPT 與 FAT32 結構檢查；並非完整檔案系統健檢")
    except ValueError as exc:
        return Result(State.UNKNOWN_OR_DAMAGED, str(exc))
