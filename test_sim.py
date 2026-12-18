"""合成測試樣本只存在行程自有 RAM，不產生或格式化磁碟。"""

import unittest
from struct import pack_into
from uuid import UUID
from zlib import crc32

from ramdisk_sim import RamDisk, SECTOR, State, classify

SECTORS = 131072
START = 2048
LAST = SECTORS - 34
FAT_SECTORS = 1024
RESERVED = 32


def gpt_header(here, alternate, table, entries):
    sector = bytearray(SECTOR)
    pack_into("<8sIIIIQQQQ16sQIII", sector, 0, b"EFI PART", 0x10000,
              92, 0, 0, here, alternate, 34, LAST,
              UUID("f8e191bb-0158-400a-a18e-5968cd149811").bytes_le,
              table, 128, 128, crc32(entries))
    pack_into("<I", sector, 16, crc32(sector[:92]))
    return bytes(sector)


def fixture():
    disk = RamDisk(SECTORS)
    mbr = bytearray(SECTOR)
    pack_into("<B3sB3sII", mbr, 446, 0, b"\0\x02\0", 0xee, b"\xff" * 3,
              1, SECTORS - 1)
    mbr[510:] = b"\x55\xaa"
    disk.write(0, bytes(mbr))
    entries = bytearray(128 * 128)
    pack_into("<16s16sQQQ", entries, 0,
              UUID("ebd0a0a2-b9e5-4433-87c0-68b6b72699c7").bytes_le,
              UUID("f8e191bb-0158-400a-a18e-5968cd149812").bytes_le, START, LAST, 0)
    name = "RAMDISK".encode("utf-16le")
    entries[56:56 + len(name)] = name
    disk.write(1, gpt_header(1, SECTORS - 1, 2, entries))
    disk.write(2, bytes(entries))
    disk.write(SECTORS - 33, bytes(entries))
    disk.write(SECTORS - 1, gpt_header(SECTORS - 1, 1, SECTORS - 33, entries))

    boot = bytearray(SECTOR)
    boot[:11] = b"\xeb\x58\x90MSWIN4.1"
    pack_into("<HBHBHHBHHHIIIHHIHH", boot, 11, SECTOR, 1, RESERVED, 2, 0, 0,
              0xf8, 0, 63, 255, START, LAST - START + 1, FAT_SECTORS, 0, 0, 2, 1, 6)
    pack_into("<BBBI11s8s", boot, 64, 0x80, 0, 0x29, 0x12345678, b"NO NAME    ", b"FAT32   ")
    boot[510:] = b"\x55\xaa"
    disk.write(START, bytes(boot))
    disk.write(START + 6, bytes(boot))
    info = bytearray(SECTOR)
    pack_into("<I", info, 0, 0x41615252)
    pack_into("<III", info, 484, 0x61417272, 0xffffffff, 0xffffffff)
    pack_into("<I", info, 508, 0xaa550000)
    disk.write(START + 1, bytes(info))
    disk.write(START + 7, bytes(info))
    fat = bytearray(SECTOR)
    pack_into("<III", fat, 0, 0x0ffffff8, 0x0fffffff, 0x0fffffff)
    disk.write(START + RESERVED, bytes(fat))
    disk.write(START + RESERVED + FAT_SECTORS, bytes(fat))
    return disk


class BlockTests(unittest.TestCase):
    def test_read_write_first_middle_last(self):
        disk = RamDisk(5)
        disk.write(0, b"A" * SECTOR)
        disk.write(2, b"B" * SECTOR + b"C" * SECTOR)
        disk.write(4, b"D" * SECTOR)
        self.assertEqual(disk.read(0, 5),
                         b"A" * SECTOR + bytes(SECTOR) + b"B" * SECTOR +
                         b"C" * SECTOR + b"D" * SECTOR)

    def test_reject_without_mutation(self):
        disk = RamDisk(4)
        disk.write(3, b"Z" * SECTOR)
        before = disk.read(0, 4)
        for lba, count in [(-1, 1), (0, 0), (0, -1), (4, 1), (3, 2),
                           (2**64, 1), (0, 2**64), (True, 1), (0, True)]:
            with self.subTest(lba=lba, count=count), self.assertRaises(ValueError):
                disk.read(lba, count)
        for lba, payload in [(-1, bytes(SECTOR)), (4, bytes(SECTOR)),
                             (3, bytes(2 * SECTOR)), (2**64, bytes(SECTOR)),
                             (0, b""), (0, b"X"), (0, bytearray(SECTOR))]:
            with self.subTest(lba=lba, length=len(payload)), self.assertRaises(ValueError):
                disk.write(lba, payload)
            self.assertEqual(before, disk.read(0, 4))

    def test_reject_invalid_capacity(self):
        for sectors in (0, -1, 2**64, True):
            with self.subTest(sectors=sectors), self.assertRaises(ValueError):
                RamDisk(sectors)


class ClassifyTests(unittest.TestCase):
    def test_blank_remains_blank(self):
        disk = RamDisk(128)
        self.assertEqual(classify(disk).state, State.UNINITIALIZED)
        self.assertTrue(disk.is_zero())

    def test_nonzero_last_sector_is_not_blank(self):
        disk = RamDisk(128)
        disk.write(127, bytes(511) + b"X")
        self.assertEqual(classify(disk).state, State.UNKNOWN_OR_DAMAGED)
        self.assertEqual(disk.read(127)[-1:], b"X")

    def test_protective_mbr_alone_is_not_enough(self):
        disk = RamDisk(2)
        mbr = bytearray(SECTOR)
        mbr[450] = 0xee
        pack_into("<II", mbr, 454, 1, 1)
        mbr[510:] = b"\x55\xaa"
        disk.write(0, bytes(mbr))
        self.assertEqual(classify(disk).state, State.UNKNOWN_OR_DAMAGED)

    def test_valid_and_readonly(self):
        disk = fixture()
        before = crc32(disk.read(0, disk.sectors))
        self.assertEqual(classify(disk).state, State.VALID_GPT_FAT32)
        self.assertEqual(crc32(disk.read(0, disk.sectors)), before)

    def test_gpt_bad_crc_and_backup(self):
        for lba, offset in [(1, 16), (2, 24), (SECTORS - 33, 40), (SECTORS - 1, 0)]:
            with self.subTest(lba=lba, offset=offset):
                disk = fixture()
                raw = bytearray(disk.read(lba))
                raw[offset] ^= 1
                disk.write(lba, bytes(raw))
                self.assertEqual(classify(disk).state, State.UNKNOWN_OR_DAMAGED)
                self.assertEqual(disk.read(lba), raw)

    def test_valid_crc_cannot_hide_out_of_range_partition(self):
        disk = fixture()
        entries = bytearray(disk.read(2, 32))
        pack_into("<Q", entries, 40, 2**64 - 1)
        disk.write(2, bytes(entries))
        disk.write(SECTORS - 33, bytes(entries))
        disk.write(1, gpt_header(1, SECTORS - 1, 2, entries))
        disk.write(SECTORS - 1, gpt_header(SECTORS - 1, 1, SECTORS - 33, entries))
        self.assertIn("分割區位址", classify(disk).detail)

    def test_fat_metadata_is_checked(self):
        for lba, offset in [(START, 13), (START + 1, 0), (START + 6, 13),
                            (START + RESERVED, 8), (START + RESERVED + FAT_SECTORS, 8)]:
            with self.subTest(lba=lba, offset=offset):
                disk = fixture()
                raw = bytearray(disk.read(lba))
                raw[offset] ^= 0xff
                disk.write(lba, bytes(raw))
                self.assertEqual(classify(disk).state, State.UNKNOWN_OR_DAMAGED)

    def test_fat_size_cannot_escape_partition(self):
        disk = fixture()
        for lba in (START, START + 6):
            raw = bytearray(disk.read(lba))
            pack_into("<I", raw, 32, 0xffffffff)
            disk.write(lba, bytes(raw))
        self.assertIn("宣告大小越界", classify(disk).detail)


if __name__ == "__main__":
    unittest.main(verbosity=2)
