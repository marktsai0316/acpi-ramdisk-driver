# ACPI RAM Disk：VM 預留記憶體唯讀探針

本資料夾可獨立放入原型專案，未修改 Python 模擬程式。實驗鏈：
OVMF 啟動 EFI App → 動態配置 1 頁 ACPI NVS 並寫入固定 16 bytes →
安裝修正了位址及 checksum 的 SSDT → Windows PnP 配對 `ACPI\RDL0001` →
KMDF 核對唯一的 raw/translated 記憶體資源 → 唯讀比對 marker → 立即解除映射。

ACPI NVS 是本次 VM 實驗的選型，不代表 plan.md 中最終 UEFI 記憶體類型已選定。
ASL 中的位址是不可直接使用的樣板，不可用 QEMU `-acpitable` 注入原始 AML。
不建立磁碟、不含 Service/IOCTL、不接受使用者位址、不對實體機寫入。
驗證是針對測試韌體可信的 VM；marker 不是安全認證，也非可重用的記憶體讀取介面。

## 建置

需 Bash、Python 3、C 編譯器、ACPICA iASL、EDK II `edk2-stable202502` 標頭、
Clang/lld 及 Microsoft Windows WDK/SDK 26100、KMDF 1.33。
在此目錄以絕對路徑執行：

```sh
EDK2=/path/to/edk2 WDK=/path/to/WindowsKits10 \
LLVM_BIN=/path/to/llvm/bin IASL=/path/to/iasl bash build.sh
```

產生 `build/RmMarker-good.efi`、`build/RmMarker-bad.efi`、`build/ram-marker.sys`
及 INF。EFI 與 SYS 未簽署；本腳本不產生 CAT，也不變更任何安全設定。
Windows 安裝前，先用 WDK Inf2Cat 建立目標版本的 catalog，並以你的 VM 測試簽署流程
簽署 driver package；僅在有快照、已配置測試簽章與 kernel debugger 的隔離 VM 驗證。
以原生 WDK 工具檢查 INF/簽章及是否能安裝，本次未執行此步。

## Windows VM 驗收（待實跑）

1. 使用 QEMU x64＋OVMF 與可還原的 Windows VM；先做快照。準備一個測試 FAT 磁碟，
   放入兩個 EFI App。以支援相應 EFI 簽章的測試 OVMF 設定開機。
2. **每組從冷開機開始，EFI Shell 每次只執行一個 App 一次。** 執行 Good 或 Bad App，
   確認 EFI Shell 顯示 `NVS page and SSDT installed`，同一次開機從 Shell 啟動已驗證
   正確的 Windows Boot Manager。中間不要重開機，否則 SSDT 和 marker 不再是本輪資料。
   NoTable 組完全不執行 App。
3. 在 Windows VM 管理員 PowerShell，僅於 Good/Bad 組用
   `pnputil /add-driver .\ram-marker.inf /install` 安裝已簽署的測試套件；
   若尚需重啟，下一次開機需再次執行該組 EFI App。
4. 透過 WinDbg 保存每組獨立的 kernel debug log；開機前啟用 IHVDRIVER 的 Error 層級。
   保存本輪 EFI App、INF/CAT/SYS 的 SHA-256，並確認 Windows 裝置實際綁定 RamMarker。
   可另在客體收集實際載入的 `RDMARK01` SSDT 供比對，不能把暫存樣板當作實際載入版本。
5. 對每組執行 `.\verify-vm.ps1 -Mode Good -BootLog .\good.log`（另測
   `BadMarker`、`NoTable`，指定各自的 log）。Good 應 PnP 成功且出現
   `PASS marker matched`；BadMarker 應出現 `reject marker mismatch` 且 PnP 啟動失敗；
   NoTable 不應枚舉此裝置。

已驗證：ACPICA 編譯／執行 SSDT、Linux 測試資源邊界、AML checksum 及 EFI protocol 替身的成功與失敗分支、
x64 EFI 與 KMDF 的交叉編譯和連結。未驗證：QEMU/OVMF 實際啟動、Windows 枚舉、
簽章安裝、Windows 實際資源描述及唯讀映射。不把主機測試視為 Guest PASS。

參考：[Windows 原始與轉譯資源](https://learn.microsoft.com/en-us/windows-hardware/drivers/wdf/raw-and-translated-resources)、
[Windows 映射硬體資源](https://learn.microsoft.com/en-us/windows-hardware/drivers/wdf/finding-and-mapping-hardware-resources)、
[UEFI Boot Services](https://uefi.org/specs/UEFI/2.11/07_Services_Boot_Services.html)。
