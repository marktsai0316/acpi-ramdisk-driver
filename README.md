# ACPI RAM Disk Driver：使用者模式模擬原型

依 plan.md 0.1 Draft 驗證 RD-04、RD-05 的辨識流程，以及 RD-34 的
模擬區塊界限。此原型不讀取路徑、外部映像、裝置或實體位址，也不建立
磁碟分割區、不自動格式化。測試所需 GPT 與 FAT32 樣本完全在程式自有
RAM 中合成。

## 一鍵驗證

進入 Repository 根目錄。兩個版本均不需要系統管理員權限或第三方套件；
建議至少有 256 MiB 可用記憶體。

### 原生 PowerShell（不需要 Python）

- Windows PowerShell 5.1 或 PowerShell 7：`.\run_tests.ps1`
- Ubuntu / WSL2（已安裝 PowerShell 7）：`pwsh -NoProfile -File ./run_tests.ps1`

也可使用獨立的 PowerShell 行程：

```powershell
powershell.exe -NoProfile -File .\run_tests.ps1
```

若本機的 Execution Policy 阻擋腳本，請先確認原始碼可信並依組織政策處理。
PowerShell 版模組位於 `powershell/RamDiskSim.psm1`，測試樣本及驗收位於
`powershell/Test-RamDiskSim.ps1`。使用 PowerShell 語法與內建 .NET API，
不呼叫 Python、不用 Pester、不編譯 C#。三個 PowerShell 檔案採 UTF-8 BOM，
以支援 Windows PowerShell 5.1 的繁體中文訊息。

### 原有 Python 版本

- Ubuntu / WSL2：`python3 -B run_tests.py`
- Windows PowerShell：`py -3 -B .\run_tests.py`

原有版本需要 Python 3.10 以上；已驗證 Linux / Python 3.12。

兩個腳本都列印三種狀態，再執行測試，成功結束碼為 0，失敗為 1。
PowerShell 版另加入標準 CRC32 向量及獨立讀回資料的檢查。
PowerShell 版尚未實際執行驗證；可用附帶的 GitHub Actions workflow 自動測試
Windows PowerShell 5.1 與 Windows／Ubuntu PowerShell 7。

## 判斷規則

| 結果 | 含意 |
| --- | --- |
| UNINITIALIZED | 自有模擬映像全區為零。只是原型規則，不代表可以格式化真實磁碟。 |
| VALID_GPT_FAT32 | Protective MBR、主／備 GPT CRC、分割區範圍與 FAT32 基本結構均通過。不是完整檔案系統健檢。 |
| UNKNOWN_OR_DAMAGED | 結構損毀或不在支援範圍，例如 MBR-only、多個分割區、其他檔案系統。一律不修改映像。 |

限定 512-byte 邏輯磁區、256 MiB 以內、單一 Microsoft Basic Data
分割區。FAT32 檢查涵蓋 BPB、叢集數、FSInfo、備份開機磁區與根目錄
FAT 起始項目；不遍歷檔案、目錄或叢集鏈，不做修復。
讀回資料是獨立的 bytes；不合法區塊讀寫一律拒絕，失敗寫入不改原資料。

未包含 ACPI 資源映射、KMDF、Windows Service、Windows Fixed Disk、
S4、真正的檔案系統格式化或原生 Driver 驗證。

參考：[UEFI 2.11 GPT 格式](https://uefi.org/specs/UEFI/2.11/05_GUID_Partition_Table_Format.html)、
[Microsoft FAT 規格 1.03](https://www.pcjs.org/documents/papers/microsoft/MS_FAT_OVERVIEW_103-2000-12-06.pdf)。
