# Architecture｜現況與目標分開

## 已存在的兩條驗證路徑

| 路徑 | 入口 | 能證明 | 不能證明 |
|---|---|---|---|
| 使用者模式 Python／PowerShell | `run_tests.py`、`run_tests.ps1` | 合成映像辨識與模擬區塊界限 | 真實磁碟、安全初始化、驅動 PnP 或 S4 |
| VM 唯讀 marker | `vm-marker/` | 主機端交叉建置與 ACPICA 測試已完成。設計為 EFI 保留一頁 4 KiB，安裝 SSDT，Windows 驅動比較固定 16 bytes 後解除映射。 | Windows guest 尚未實跑，未證明實際指派與同頁比對；不是 Windows Disk I/O 或可用的記憶體存取介面。 |

`_CRS` 描述資源，不代替韌體保留記憶體。測試用 ASL 含待 EFI App 處理的樣板位址；不能將原始 AML 直接用於正式驗收。依[公開 marker 文件](https://github.com/marktsai0316/acpi-ramdisk-driver/tree/1301f2dfe4405bf4a02cb94c45cdd03f0740ccd9/vm-marker)。

## 目標分層（不是現況）

```text
UEFI 預留記憶體 → ACPI 資源描述 → Windows PnP 資源
                                     ↓
Windows Storage Stack ↔ RAM Disk Driver ↔ 受控區塊傳輸 ↔ Windows Service
                                                               ↕
                                                    本機 SSD/HDD Raw Image
```

| 元件 | 責任與邊界 |
|---|---|
| UEFI／ASL | 讓記憶體保留與資源描述一致；正式產品的記憶體型別和 Hardware ID 待定。 |
| Driver | 只接受本裝置獲配的資源；核對起點、長度與範圍，拒絕越界與溢位。磁碟資料通路與 Service 控制介面分開；介面方案待批准。 |
| 檔案系統辨識 | 有效則保留；確定未初始化才進初始化分支；未知／異常不寫入。不要將模擬判準直接用於產品。 |
| Service | 執行已授權的 Enable／Disable，透過 Driver 備份與還原。設備不符、環境不符或檔案不符就回報，不接觸任意物理位址。 |
| 原始映像 | 維持逐位元組格式。候選的暫存、交易提交、有效路徑指標和 checksum 放在檔案本體之外；設計仍待確認。 |

## S4 候選流程（待證）

備份前協調並完成 Flush，暫停新的會變更內容的 I/O，確認候選映像完整後才提交；喚醒時驗證資源與映像，還原完成前不開放磁碟 I/O。**不可假設 Service 收到通知就有足夠時間，或有能力阻止所有 S4 路徑。** 以 OS 實測證據及已批准的失敗政策決定實作。尚無 S4 實跑結果。
