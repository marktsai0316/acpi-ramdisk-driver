# Verification｜可執行測試與 Windows VM 驗收

## 1. 由 repo 根目錄執行既有模擬

```powershell
git branch --show-current
git rev-parse HEAD
git status --short
py -3 -B .\run_tests.py
powershell.exe -NoProfile -File .\run_tests.ps1
```

```bash
python3 -B run_tests.py
pwsh -NoProfile -File ./run_tests.ps1
```

歷史基準：Python 11 項、PowerShell 12 項。覆蓋正常、未知／損毀和範圍限制，預期結束碼 0。這些是使用者模式測試；不是本次文件生成重新執行的結果。請用 [CI run](https://github.com/marktsai0316/acpi-ramdisk-driver/actions/runs/50234887798) 核對 Windows PowerShell 5.1、Windows PowerShell 7、Ubuntu PowerShell 7 的記錄。

## 2. Windows x64 VM 就緒與建置

| 檢查 | 通過條件 |
|---|---|
| 宿主 | 有 QEMU x64／OVMF；使用 KVM 路線時實際能初始化 KVM。Windows 11 VM 的磁碟、NVRAM、vTPM 有可還原基準，不接宿主實體磁碟。 |
| 客體 | Windows x64 正常開機，隔離測試環境；核對 WDK 的 Inf2Cat、測試套件簽章及 WinDbg 可用。未取得批准不變更系統安全設定。 |
| 建置 | 核對 EDK II、ACPICA iASL、Clang/lld、WDK/SDK 26100 與 KMDF 1.33 與 repo README；依其絕對路徑執行 `vm-marker/build.sh`，核對輸出的兩個 EFI 與 SYS/INF。建置腳本不產生簽署的 CAT。 |
| 證據 | 記錄 repo SHA、環境版本、各組冷啟動識別、EFI/INF/CAT/SYS 摘要及各組 WinDbg log。 |

工具／ISO 步驟見 [Ubuntu Windows 11 VM 指南](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/1301f2dfe4405bf4a02cb94c45cdd03f0740ccd9/docs/UBUNTU-WINDOWS-11-VM-QUICKSTART.md)；簽章、啟動與指令依 [marker README](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/1301f2dfe4405bf4a02cb94c45cdd03f0740ccd9/vm-marker/README.md) 執行。

## 3. 三組獨立冷開機（尚未執行）

Good／BadMarker 從 UEFI Shell 執行對應 EFI App，一次只執行一個，再從**同一次開機**進 Windows Boot Manager，不先重開。NoTable 不跑 EFI App。每組獨立擷取本輪開機的 log，並確認 debugger 本輪確實已連線。

| 測試 | 驗收條件 |
|---|---|
| Good | EFI 實際配置、實際載入的 `RDMARK01` SSDT `_CRS` 與 Windows raw／translated 所描述的資源經驗證對應同一頁，容量 4 KiB；PnP 綁定並啟動目標驅動，且本輪 log 有 `PASS marker matched`。若無足夠位址證據，不得判為端到端通過。 |
| BadMarker | 使用相同流程、錯誤 marker；裝置可列舉但驅動拒絕啟動，本輪 log 有 `reject marker mismatch`，不能以裝置存在判成功。 |
| NoTable | 確認本輪未載入測試 SSDT、沒有 present 的 `ACPI\GBT5566`，也沒有本輪 marker 驗證訊息。空白或無法證明出處的 log 不算。 |

在 Windows guest 內分別執行下列既有輔助檢查；每條指令在**對應的一次開機**內執行，不是同一輪連跑：

```powershell
.\verify-vm.ps1 -Mode Good -BootLog .\good.log
.\verify-vm.ps1 -Mode BadMarker -BootLog .\bad.log
.\verify-vm.ps1 -Mode NoTable -BootLog .\notable.log
```

腳本不替你證明「同一頁」或 log 來源；結果需與本輪 EFI、實際載入表格、PnP 資源及 debugger 佐證一起判定。記錄每案為通過／失敗／未執行；未執行須寫明缺哪項環境或證據。

## 4. 產品後續驗收（待設計／待批准）

以獨立測試磁碟和 VM 驗證固定磁碟屬性、僅在確認空白才初始化、損毀資料不改寫、Service 權限、Disable 使用中處理。S4 驗收需覆蓋正常還原、磁碟空間不足、映像缺失或中斷、尚未還原時的 I/O 阻擋，以及設定變更不干擾既有還原。沒有定案的行為不能寫成已通過。
