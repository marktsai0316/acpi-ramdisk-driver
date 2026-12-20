# ACPI RAM Disk Driver｜需求基準（AI Coding 摘編）

來源：私人 plan.md 0.1 Draft（2026-12-18）。保留需求 ID，未定案項目不升格為規格。已確認是需求決議，不等於已實作。

## 已確認

| ID | 需求與可驗收行為 |
|---|---|
| RD-01、RD-03 | UEFI 在 Windows 接手前保留實體記憶體；ACPI ASL 提供其位址與容量。 |
| RD-02 | Windows 呈現為 Fixed Disk，不是 Removable Disk。 |
| RD-04、RD-05 | 自動識別檔案系統；只在確定未初始化時建立 GPT＋FAT32。可識別資料須保留。辨識失敗不能當作空白；RD-24 正式處理流程仍待定。 |
| RD-40、RD-44 | Windows Service 透過 Driver 支援 Enable／Disable。 |
| RD-30、RD-49 | S4 前備份；S4 Resume 後將映像還原到預留記憶體。 |
| RD-50 | 無額外表頭的 Raw Disk Image，大小等於 RAM Disk，逐位元組保存 GPT、分割區與 FS；Service 透過 Driver 傳輸區塊，不直接存取實體記憶體。 |
| RD-51、51.1–51.6 | 預設 `%ProgramData%\RamDisk\Backup\ramdisk.img`，授權管理員可設定；新設定於下次備份生效。第一版只允許本機非揮發 SSD／HDD，不用 USB／NAS／RAM Disk。檢查絕對路徑、空間、權限、裝置與單檔大小上限；不得影響未完成的還原。 |
| RD-51 設計方向 | `HKLM\SYSTEM\CurrentControlSet\Services\RamDiskService\Parameters` 下的 `ImagePath` 使用 `REG_EXPAND_SZ`。交易狀態欄位不是已定案介面。 |

## 待確認與技術待證

| ID | 尚未定案 |
|---|---|
| RD-06–09 | 正式保留記憶體類型、64 位元與 4 GB 以上、第一版是否單碟、容量來源。 |
| RD-10–13 | 正式 Hardware ID、採用 `_CRS`／QWordMemory、初始化旗標、額外方法。VM 的 `ACPI\GBT5566` 與 ACPI NVS 只屬實驗。 |
| RD-14–20 | KMDF 與 Windows Storage Stack 的整合方式、支援版本、PnP、邏輯／實體磁區、磁碟代號與 INF/CAT/SYS 發布。 |
| RD-21–26 | 分割區數、類型、標籤與對齊、未知／損毀時回報、手動格式化與分割管理；由 Driver 或 Service 主導初始化也未定。 |
| RD-27–29、31–33 | UEFI 至 Windows 資料保留、Restart、S3、S5、Driver 重載和動態記憶體回收；另須釐清 S0 Modern Standby／Fast Startup。 |
| RD-34–39、41–43 | 資源與區塊邊界、安全介面、Windows 磁碟存取權、簽章，及 Linux Driver、選配 GUI、WPP/WinDbg、VM 自動化的正式範圍。 |
| RD-45–48 | Disable 是否保留資料、Offline 或移除裝置、Service SID、自動啟動與磁碟預設 Online。 |
| RD-51.7–51.8、52–56 | 防路徑重新導向、設定失敗保留舊值、備份校驗／壓縮／加密、獨立 metadata、失敗是否保留上一份有效備份並阻止 S4。 |

## 關卡

1. **現階段：**沿用原型，先取得 Windows VM 唯讀三案證據；確認 OS 指派的是同一頁。
2. **待批准：**驗證固定磁碟模型，再做受控初始化；先定義正式未初始化判準，不將「全零」模擬判斷直接搬到實體磁碟。
3. **待批准：**定義 Service 控制、停用語意與權限。
4. **待批准：**確認 S4 的可行電源協調、備份失敗政策及還原完成前的 I/O 阻擋，再實作備份／還原。原計畫的 P0 至少包含以上資源、固定磁碟、空白判斷、S4 備份與還原 I/O 全部驗證。
