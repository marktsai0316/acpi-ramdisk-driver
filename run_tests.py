"""一鍵執行模擬驗收；只使用 Python 標準函式庫。"""

import unittest

from ramdisk_sim import RamDisk, SECTOR, classify
from test_sim import fixture


if __name__ == "__main__":
    bad = RamDisk(128)
    bad.write(127, b"X" * SECTOR)
    for name, disk in (("全零映像", RamDisk(128)), ("合成 GPT＋FAT32", fixture()),
                       ("未知資料", bad)):
        result = classify(disk)
        print(f"{name}: {result.state.value} | {result.detail}", flush=True)
    del disk
    suite = unittest.defaultTestLoader.loadTestsFromName("test_sim")
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    raise SystemExit(0 if result.wasSuccessful() else 1)
