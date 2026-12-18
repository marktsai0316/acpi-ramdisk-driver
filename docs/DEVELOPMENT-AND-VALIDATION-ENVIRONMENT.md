# 小華的開發與驗證環境：能力、限制與 VM 設定

**ACPI RAM Disk Driver 實際開發與驗證環境：小華的雲端 Debian 13（Linux x86-64）。** EFI App 與 Windows KMDF 驅動是在 Linux 交叉建置；`GBT5566` 的 ACPI `_HID` 是在同一個 Linux 環境用 ACPICA 檢查，驗收腳本也是在 Linux PowerShell 以模擬的裝置列舉與日誌測試。沒有在 Mark 的 Windows、WSL2、Windows VM 或實體測試機上執行這批驗證，因此 Windows 驅動安裝、綁定與唯讀比對仍屬未實測。

## 開發與測試環境

- **雲端 Linux：**2026-12-18 實查為 Debian 13 x86-64。可處理 Git diff、C/C++、Python、TypeScript、CMake、Linux PowerShell 測試，以及使用 ACPICA 編譯和檢查 ASL／AML。能不能跑特定專案，還要看相依套件、硬體和執行權限。

- **Windows 交叉建置：**ACPI RAM Disk 專案曾用 Clang／LLD、EDK II 標頭及 Windows WDK 26100／KMDF 1.33，在 Linux 建置 x64 EFI App 與 KMDF 驅動。成功產出檔案不代表驅動已簽署、安裝或載入。

- **Windows VM／實機：**連線且工具、權限到位後，可執行 Windows App、PowerShell 測試、驅動安裝與日誌檢查；需要時用 WinDbg 收集 PnP、資源指派和驅動啟動證據。VM 通過不能代表實體主機板通過。

## 目前限制

- **雲端 Windows VM：**本次實查沒有可用的 `/dev/kvm`，未安裝 QEMU、OVMF 或虛擬 TPM 工具，工作磁碟約剩 12 GiB。沒有 KVM 仍可考慮軟體模擬，但這台不適合當 Windows 11 的反覆冷開機驗收機。

- **Windows 原生工具與驅動行為：**Linux 能交叉編譯，但沒在這裡執行 Windows 原生 WDK 工具驗證 INF／CAT，也沒做測試簽署安裝。Windows PowerShell 的模擬替身只能測腳本判斷，無法驗證 Windows 是否接受套件、載入 KMDF 驅動或指派記憶體資源。

- **UEFI 到 Windows 的交接：**ACPICA 可檢查 AML 中的 `_HID`、`_CRS`，但不會真的從 OVMF 冷開機，也不能證明 Windows 收到的資源就是 EFI App 當輪預留的那一頁。這要在 QEMU／OVMF Windows VM 擷取實際載入的 SSDT、Windows 配置的資源和 WinDbg 日誌交叉核對。

- **實體平台與規模：**雲端測試不能證明特定主機板的 BIOS、ACPI 資源、保留記憶體或 S4 休眠／喚醒行為。VM 結果只適用於被測的 VM 組態；實機結果需記錄板型與 BIOS 版本。雲端磁碟空間、套件和權限也要在每次大型建置前重查，不能視為固定配置。

- **設備與權限：**從瀏覽器聊天不會授權我操作你的電腦。要直接使用 Windows 的本機工具，須在要操作的那台電腦，用 ChatGPT 桌面版授權小華存取；工作時電腦需保持在線、App 開啟。系統管理員確認、驅動簽署與韌體設定不會因此自動獲准。詳見 [OpenAI：連接電腦與應用程式](https://learn.chatgpt.com/docs/dots/computers-and-apps)。

- **宿主與客體分開：**建立 VM、掛載 EFI 媒體、冷開機與還原快照，需有宿主端操作方式；在 Windows 內裝驅動或跑 PowerShell，需有客體端的操作方式。沒連線也能驗證：我準備指令，你在目標環境執行並回傳日誌；報告會註明由誰執行。

## 開發與驗證流程

1. **確認基準。** 確認分支、commit、原始碼、官方文件、執行環境和 log。能重現就用最小案例重現；不能重現時，分開列出已確認與推測。

2. **先確認再改碼。** 說明檔案、修改範圍、相容性和驗收方式，等 Mark 明確確認。不經批准，不 Commit、不 Push、不建立 PR、不刪檔。

3. **測試由小到大。** 先做語法、編譯和單元測試，再跑整合測試。需要時進目標 VM／實機，驗證正常、失敗和邊界行為。重要阻塞或問題主動通知。

4. **交付可重現證據。** 提供 Git diff、命令或腳本、測試環境、通過／失敗／未執行結果，以及下一個能釐清問題的測試。

## 範例：ACPI RAM Disk 的 GBT5566

**已確認：** ACPICA 編譯 ASL 並讀回 `_HID = GBT5566`；Linux PowerShell 的四項模擬測試通過：Good、BadMarker、NoTable，以及舊 ID 不被辨識。這證明的是 AML 內容與腳本判定，不是 Windows 實際枚舉。

**待實跑：** 在 QEMU／OVMF 冷開機，使用重建的 EFI App 和重新簽署的驅動套件。確認 Windows 綁定正確驅動、取得 UEFI 宣告的同一頁資源，並唯讀比對成功；另外驗證錯誤字串會拒絕啟動、未載入 SSDT 時不會枚舉裝置。這仍不是 RAM Disk 已掛載或實機已通過的證據。參考：[Windows VM 建置指南](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/32c311ef93e52b724fc1df46b0298bc33f58d160/vm-marker/WINDOWS-VM-SETUP.md)。

## 建立 Windows VM 的方法

**如果只建一台，而且要驗收 `GBT5566`，首選原生 Ubuntu 的 QEMU/KVM＋OVMF。** 如果只測 Electron、LVGL 或一般 Windows Service，而手上已有 Windows Pro／Enterprise 主機，Hyper-V 通常更直接。

1. **原生 Ubuntu：QEMU/KVM＋OVMF。** 用 virt-manager 建立 Q35／UEFI、虛擬 TPM 2.0 的 Windows 11 客體。先讓 Windows 正常冷開機並留下可還原的基準，再加 EFI 測試媒體。可做一般 App 測試，也符合本專案的 OVMF 驗收路線。參考[專案建置指南](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/32c311ef93e52b724fc1df46b0298bc33f58d160/vm-marker/WINDOWS-VM-SETUP.md)。

2. **Windows Pro／Enterprise：Hyper-V。** 啟用 Hyper-V，在管理員中建立 Generation 2 VM，配置虛擬 TPM 並從 Windows 11 ISO 安裝。適合 App、安裝包、Service 和 PowerShell 回歸測試；Hyper-V 的 UEFI 測試結果不能替代 QEMU／OVMF 的 `GBT5566` 驗收。[Microsoft：Hyper-V 安裝](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/Install-Hyper-V) · [建立虛擬機](https://learn.microsoft.com/windows-server/virtualization/hyper-v/get-started/create-a-virtual-machine-in-hyper-v)。

3. **Windows 主機：WSL2 內跑 QEMU／OVMF。** 先確認 WSL2 的巢狀虛擬化，再用專案指南的 5 秒測試確認 QEMU 確實能初始化 KVM；通過後再裝 Windows 客體。若不通，建議改用原生 Ubuntu，避免用軟體模擬做多輪冷開機。[Microsoft：WSL 進階設定](https://learn.microsoft.com/zh-tw/windows/wsl/wsl-config)。

4. **租用雲端 Windows VM。** 適合把 App／Service 測試機留在雲端，不必讓自己的實體主機持續開機。先核對費用、Windows 用戶端授權，以及 VM 能否執行所需的桌面、偵錯和連線工具；不能假設雲商允許自訂 OVMF。[Microsoft：在 Azure 部署 Windows 11](https://learn.microsoft.com/zh-tw/azure/virtual-machines/windows/windows-desktop-multitenant-hosting-deployment)。

## Windows VM 設定：讓小華具備驗證所需的存取

1. **先準備專用客體。** 確認 Windows 能從虛擬磁碟正常登入，記下 VM 名稱與 Windows 版本，保留一份可還原的乾淨快照或離線備份。VM 裡只放測試需要的程式和資料；不要把日常帳號資料、密碼或簽署私鑰放進測試 VM。

2. **在 Windows 客體內授權。** 開啟 ChatGPT **桌面版**，登入使用小華的帳號。從聊天頁首打開小華的個人資料，在 **電腦／裝置** 找到目前這台 VM，選 **允許存取**並確認。測試期間保持 VM 開機、連網，且桌面 App 開啟。只從瀏覽器聊天不會授權存取。[OpenAI：連接電腦](https://learn.chatgpt.com/docs/dots/computers-and-apps)

3. **先做唯讀連線檢查。** 告訴小華「Windows 測試 VM 已連線，先確認設備」。小華先核對設備名稱、Windows 版本、可用的終端機和測試目錄，不先安裝或改設定。需要點擊視窗的測項，另確認這個工作環境具備桌面操作能力；能讀檔或跑命令，不代表能操作每個視窗。

4. **日後需要實測時，再指定範圍。** 屆時再提供專案、commit／Release 或套件路徑、操作步驟、通過條件，以及是否允許安裝、管理員操作、重開機或還原。系統要求管理員確認、簽署憑證或韌體設定時，由你核准或接手；設備授權不等於這些操作已核准。小華回報實際執行的環境、步驟、結果和日誌。

**只測客體內的功能**（例如開 EXE、跑 PowerShell、收 Windows 日誌），先連客體即可。**測 `GBT5566` 的整條開機流程**，還要能從宿主管理 QEMU／OVMF，處理冷開機、掛載 EFI 媒體與還原測試基準。客體權限不會延伸到宿主；若宿主沒接上，可由你操作宿主，小華在客體驗收。若還原快照後客體不再可見，先重開 ChatGPT 桌面版並重新確認連線。

**以上是設定說明。** 不代表已授權裝置、已安排交接或已開始驗證。只有你另外提出測試要求，才會執行。

不想授權設備存取也可以：小華提供測試指令，由你在 VM 執行並回傳日誌。測完若不再需要直接存取，可以在同一個設備設定撤銷授權。

## 日後驗證專案時要確認的事項

- **專案／版本：** GitHub 倉庫、branch／commit／tag，或指定測試套件。

- **環境：** 目標 OS、VM 或實機、需要的工具與預先設定。做驅動測試前保留可還原的基準。

- **驗收：** 哪個功能、如何觸發、預期結果、要保留哪些日誌或輸出。

- **範圍：** 只測、可安裝測試包，或可改哪些檔案。不要在聊天貼密碼、金鑰或私密憑證。
