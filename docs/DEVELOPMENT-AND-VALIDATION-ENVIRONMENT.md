# 小華的開發與驗證環境：能力、限制與 VM 設定

**ACPI RAM Disk Driver 實際開發與驗證環境：小華的雲端 Debian 13（Linux x86-64）。** EFI App 與 Windows KMDF 驅動是在 Linux 交叉建置；`GBT5566` 的 ACPI `_HID` 是在同一個 Linux 環境用 ACPICA 檢查，驗收腳本也是在 Linux PowerShell 以模擬的裝置列舉與日誌測試。沒有在 Mark 的 Windows、WSL2、Windows VM 或實體測試機上執行這批驗證，因此 Windows 驅動安裝、綁定與唯讀比對仍屬未實測。

## 開發與測試環境

| 環境 | 開發與驗證能力 | 這次已驗證／限制 |
| --- | --- | --- |
| **雲端 Linux**：Debian 13 x86-64（2026-12-18 實查） | Git diff、C/C++、Python、TypeScript、CMake、Linux PowerShell；用 ACPICA 編譯與檢查 ASL／AML。 | `GBT5566` 的 ACPICA 和 PowerShell 模擬測試在此執行。其他專案仍取決於套件、硬體與權限。 |
| **Windows x64 交叉建置**：在 Linux 執行 | 用 Clang／LLD、EDK II 標頭及 Windows WDK 26100／KMDF 1.33 建置。 | ACPI RAM Disk 專案曾交叉建置 EFI App 與 KMDF 驅動；產出檔案不等於已簽署、安裝或載入。 |
| **Windows VM／實機** | 連線、工具與權限到位後，可實跑 Windows App、PowerShell、驅動安裝；用 WinDbg 收集 PnP、資源指派和驅動啟動證據。 | 這批 `GBT5566` 尚未在 Windows VM 或實機跑過。VM 通過也不能代表實體主機板通過。 |

## 連線後，小華能做哪些事

| 環境 | 能做的事 | 需要的權限或限制 |
| --- | --- | --- |
| Linux 主機或 Linux VM | 讀原始碼、看 Git diff；用 CMake、Docker、Python 建置與測試；分析 MicroDuck 日誌、觀察可見的 GPU／記憶體用量、重跑小規模測試。 | 需可用的終端機與工具鏈。有宿主 libvirt 權限才能用 `virsh` 管理 VM；不等於能操作 Linux 桌面。 |
| Windows 原生環境 | 用 MSVC／WDK 建置和檢查驅動套件；用 PowerShell 跑回歸、查 PnP 和事件日誌；建置與打包 Electron／LVGL。 | 需對應工具鏈。要開 EXE、點選介面和核對畫面，另需可用且獲准的桌面操作能力。 |
| 隔離的 Windows VM | 安裝已簽署的測試驅動，核對裝置配對、資源指派和 WinDbg 日誌。 | 只做已核准的項目；冷開機、換 EFI 媒體或還原快照另需宿主操作方式。 |

**可只授權「測、不改」。** 連上機器不等於批准修改程式、安裝驅動、重開機、Commit 或 Push。回報會分開標註已執行的驗證、失敗項目及因環境或權限未執行的項目。

## 目前限制

| 項目 | 目前限制 | 所需環境或條件 |
| --- | --- | --- |
| 雲端 Windows VM | Debian 雲端機未提供 `/dev/kvm`，未安裝 QEMU、OVMF 或虛擬 TPM 工具；實查工作磁碟約剩 12 GiB。軟體模擬可考慮，但不適合反覆冷開機驗收。 | 用有 KVM、足夠空間及工具的宿主。大型建置前重查雲端容量、套件和權限。 |
| Windows 驅動 | Linux 交叉建置與 PowerShell 模擬不能證明 Windows 會接受套件、載入 KMDF 或指派資源；這批未用原生 WDK 驗 INF／CAT，也未測試簽署安裝。 | 在隔離的 Windows 測試環境用原生 WDK 檢查 INF／CAT，測試簽署、安裝並查驗 PnP。 |
| UEFI 到 Windows | ACPICA 可檢查 `_HID`／`_CRS`，不能證明 Windows 收到 EFI App 當輪預留的同一頁。 | 在 QEMU／OVMF Windows VM 冷開機，比對實際載入的 SSDT、Windows 資源和 WinDbg 日誌。 |
| 實體平台 | 雲端或 VM 測試不能證明特定主機板的 BIOS、ACPI 資源、保留記憶體或 S4 休眠／喚醒行為；VM 結果只適用於被測組態。 | 用目標實機驗證，記錄板型與 BIOS 版本。 |
| 設備與權限 | 從瀏覽器聊天不會授權控制電腦；設備授權也不會自動批准管理員操作、驅動簽署或韌體設定。 | 要直接用 Windows 本機工具，在該機的 ChatGPT 桌面版授權，並保持在線及 App 開啟。[OpenAI 連線說明](https://learn.chatgpt.com/docs/dots/computers-and-apps) |
| 宿主與客體 | 建 VM、掛 EFI 媒體、冷開機及還原快照屬宿主操作；裝驅動和跑 PowerShell 屬客體操作。兩邊權限分開。 | 依測項提供所需端的操作方式。若不連線，可由 Mark 在目標環境執行指令並回傳日誌，報告會註明執行者。 |

## 開發與驗證流程

| 步驟 | 工作 | 做法與產出 |
| --- | --- | --- |
| 1 | 確認基準 | 確認分支、commit、原始碼、官方文件、執行環境和 log。能重現就用最小案例重現；不能重現時，分開列出已確認與推測。 |
| 2 | 先確認再改碼 | 說明檔案、修改範圍、相容性和驗收方式，等 Mark 明確確認。不經批准，不 Commit、不 Push、不建立 PR、不刪檔。 |
| 3 | 測試由小到大 | 先做語法、編譯和單元測試，再跑整合測試。需要時進目標 VM／實機，驗證正常、失敗和邊界行為。重要阻塞或問題主動通知。 |
| 4 | 交付可重現證據 | 提供 Git diff、命令或腳本、測試環境、通過／失敗／未執行結果，以及下一個能釐清問題的測試。 |

## 範例：ACPI RAM Disk 的 GBT5566

| 狀態 | 證據或待驗事項 |
| --- | --- |
| 已確認 | ACPICA 編譯 ASL 並讀回 `_HID = GBT5566`；Linux PowerShell 的四項模擬測試通過：Good、BadMarker、NoTable，以及舊 ID 不被辨識。這證明的是 AML 內容與腳本判定，不是 Windows 實際枚舉。 |
| 待實跑 | 在 QEMU／OVMF 冷開機，使用重建的 EFI App 和重新簽署的驅動套件。確認 Windows 綁定正確驅動、取得 UEFI 宣告的同一頁資源，並唯讀比對成功；另外驗證錯誤字串會拒絕啟動、未載入 SSDT 時不會枚舉裝置。這仍不是 RAM Disk 已掛載或實機已通過的證據。參考：[Windows VM 建置指南](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/32c311ef93e52b724fc1df46b0298bc33f58d160/vm-marker/WINDOWS-VM-SETUP.md)。 |

## 建立 Windows VM 的方法

**如果只建一台，而且要驗收 `GBT5566`，首選原生 Ubuntu 的 QEMU/KVM＋OVMF。** 如果只測 Electron、LVGL 或一般 Windows Service，而手上已有 Windows Pro／Enterprise 主機，Hyper-V 通常更直接。

| 架設方式 | 適合的測試與準備 | 能否跑 `GBT5566` |
| --- | --- | --- |
| 原生 Ubuntu＋QEMU/KVM／OVMF | 一般 Windows App 與 ACPI／EFI 驗收。用 virt-manager 建 Q35／UEFI、vTPM 2.0 客體；先確認可冷開機並備份，再掛 EFI 媒體。[專案建置指南](https://github.com/marktsai0316/acpi-ramdisk-driver/blob/32c311ef93e52b724fc1df46b0298bc33f58d160/vm-marker/WINDOWS-VM-SETUP.md) | **首選。** 符合 QEMU／OVMF 驗收環境。 |
| Windows Pro／Enterprise＋Hyper-V | App、安裝包、Service、PowerShell 回歸測試。建立 Gen 2 VM，配置 vTPM 並從 Windows ISO 安裝。[啟用 Hyper-V](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/Install-Hyper-V) · [建立 VM](https://learn.microsoft.com/windows-server/virtualization/hyper-v/get-started/create-a-virtual-machine-in-hyper-v) | **不能取代。** Hyper-V 的 UEFI 結果不等同 QEMU／OVMF。 |
| Windows＋WSL2 內的 QEMU／OVMF | 不切換原生 Ubuntu；先做 5 秒測試確認巢狀 KVM，再安裝 Windows。[WSL 設定](https://learn.microsoft.com/zh-tw/windows/wsl/wsl-config) | **有條件可做。** KVM 不通時，建議改用原生 Ubuntu，不用 TCG 反覆冷開機。 |
| 租用雲端 Windows VM | App／Service 測試，不必讓本機長開。先查費用、授權和桌面、偵錯、連線能力。[Azure Windows 11](https://learn.microsoft.com/zh-tw/azure/virtual-machines/windows/windows-desktop-multitenant-hosting-deployment) | **不列為預設。** 要先確認雲商允許所需的自訂 OVMF 和開機操作。 |

### 請小華建立 VM 時要提供什麼

不用先教小華怎麼架。指定宿主、測試用途、Windows 安裝來源和允許的範圍即可。若已說明要用剛連上的 Linux 主機，就不用重複提供主機名稱。CPU、RAM、虛擬磁碟大小和安裝順序，可由小華依主機條件規劃。

| 要提供的資訊 | 範例 |
| --- | --- |
| 用哪台主機 | 指定已連線的原生 Ubuntu 主機，或說「用剛連上的 Linux 主機」。 |
| VM 要測什麼 | 一般 Windows App 相容性，或需要 QEMU／OVMF 的 `GBT5566` 驗收。 |
| Windows 安裝來源 | 提供已下載的 [Microsoft 官方 ISO](https://www.microsoft.com/software-download/windows11) 路徑；若用途符合條款，也可指定 [Windows 11 Enterprise 90 天評估版](https://www.microsoft.com/en-us/evalcenter/download-windows-11-enterprise)。 |
| 允許做到哪一步 | 例如先唯讀檢查；安裝套件、改主機設定、重開機或使用付費資源前另行確認。 |

> 用剛連上的 Linux 主機建 Windows 11 測試 VM，跑 `GBT5566` 的 QEMU／OVMF 驗收。若符合評估版條款，使用 Microsoft 官方 90 天評估版。先唯讀檢查 KVM、記憶體和磁碟；需要安裝套件或改主機設定前先問我。

需要接受 Windows 授權條款、登入 Microsoft 帳號或輸入產品金鑰時，由使用者在安裝畫面處理，不用把帳密或金鑰貼在聊天裡。

## Windows VM 設定：讓小華具備驗證所需的存取

| 步驟 | 設定 | 怎麼做 |
| --- | --- | --- |
| 1 | 先準備專用客體 | 確認 Windows 能從虛擬磁碟正常登入，記下 VM 名稱與 Windows 版本，保留一份可還原的乾淨快照或離線備份。VM 裡只放測試需要的程式和資料；不要把日常帳號資料、密碼或簽署私鑰放進測試 VM。 |
| 2 | 在 Windows 客體內授權 | 開啟 ChatGPT **桌面版**，登入使用小華的帳號。從聊天頁首打開小華的個人資料，在 **電腦／裝置** 找到目前這台 VM，選 **允許存取**並確認。測試期間保持 VM 開機、連網，且桌面 App 開啟。只從瀏覽器聊天不會授權存取。[OpenAI：連接電腦](https://learn.chatgpt.com/docs/dots/computers-and-apps) |
| 3 | 先做唯讀連線檢查 | 告訴小華「Windows 測試 VM 已連線，先確認設備」。小華先核對設備名稱、Windows 版本、可用的終端機和測試目錄，不先安裝或改設定。需要點擊視窗的測項，另確認這個工作環境具備桌面操作能力；能讀檔或跑命令，不代表能操作每個視窗。 |
| 4 | 日後需要實測時，再指定範圍 | 屆時再提供專案、commit／Release 或套件路徑、操作步驟、通過條件，以及是否允許安裝、管理員操作、重開機或還原。系統要求管理員確認、簽署憑證或韌體設定時，由你核准或接手；設備授權不等於這些操作已核准。小華回報實際執行的環境、步驟、結果和日誌。 |

| 測試情境 | 所需存取或替代方式 |
| --- | --- |
| 只測客體內的功能 | 例如開 EXE、跑 PowerShell、收 Windows 日誌，先連 Windows 客體即可。 |
| 測 `GBT5566` 的整條開機流程 | 需能從宿主管理 QEMU／OVMF，處理冷開機、掛載 EFI 媒體與還原測試基準。客體權限不會延伸到宿主；宿主沒接上時，可由 Mark 操作宿主、小華在客體驗收。還原快照後若客體不再可見，重開 ChatGPT 桌面版並重新確認連線。 |
| 不授權設備存取 | 不想授權設備存取也可以：小華提供測試指令，由你在 VM 執行並回傳日誌。測完若不再需要直接存取，可以在同一個設備設定撤銷授權。 |

**以上是設定說明。** 不代表已授權裝置、已安排交接或已開始驗證。只有你另外提出測試要求，才會執行。

## 原生 Linux 電腦：如何設定給小華使用

**先分清楚：能在 Linux 執行終端機命令，不等於能操作 Linux 桌面。** ChatGPT 桌面版已有 Linux 公開預覽，支援 Ubuntu 24.04／26.04 LTS、Debian 13、Fedora 43／44；官方說明 Linux 版可做瀏覽器操作，但尚不支援操控其他原生桌面 App。本專案沒有確認 Mark 的 Linux 宿主可直接連到小華。[OpenAI：Linux 桌面版說明](https://help.openai.com/en/articles/6825453-chatgpt-release-notes)

### 直接連線步驟

| 步驟 | 在哪裡操作 | 怎麼做 |
| --- | --- | --- |
| 1. 安裝 | 原生 Linux 主機 | 從 [ChatGPT 官方下載頁](https://chatgpt.com/download/)安裝 Linux 桌面版。Ubuntu 24.04 LTS 在公開預覽支援清單內。不要在 Windows VM 裡做這一步。 |
| 2. 登入 | Linux 桌面版 | 用目前和小華聊天的同一個 ChatGPT 帳號登入，開啟小華的對話。 |
| 3. 找到 Linux 主機 | 小華的個人資料 | 點聊天上方的小華名稱或頭像 → **電腦／裝置**（有些介面在 **自訂 → 裝置**），找「這台電腦」或 Linux 主機名稱。 |
| 4. 授權 | 裝置設定 | 若能看到這台主機，且有 **允許存取** 或 **連線**，選取並確認。保持主機在線、桌面 App 開啟。若找不到主機或按鈕，就先停在這裡；安裝 App 本身不代表已連線。[OpenAI：Dot 電腦連線](https://learn.chatgpt.com/docs/dots/computers-and-apps) |
| 5. 唯讀確認 | 與小華的對話 | 傳「Linux 已連線，只做唯讀確認」。小華先核對設備名稱、Linux 版本、專案目錄及終端機是否可用，不安裝套件、不改檔。 |

### 未能直連時的替代方式

| 情境 | 怎麼做與注意事項 |
| --- | --- |
| 需要 Linux 終端機，但 Dot 不能直連時：用 Codex 的 SSH 專案 | 從有 SSH 選項的 ChatGPT 桌面版，設定可以連到 Linux 的 SSH 主機別名，先用終端機驗證連得上；在 Linux 安裝並登入 Codex，確認登入 shell 的 `PATH` 能找到 `codex`。再到 **設定 → 連線 → SSH** 選主機和專案目錄。使用最小權限帳號、受信任金鑰及私有網路；不要把密碼或私鑰貼到聊天。這是在 **Codex 專案**使用 Linux 的檔案和 shell，不會自動把 SSH 主機加入小華的設備清單，也不等於 Linux 桌面遙控。[OpenAI：SSH 主機設定](https://learn.chatgpt.com/docs/remote-connections#connect-to-an-ssh-host) |
| 如果 Linux 只是 Windows VM 的宿主 | 能使用宿主 shell，且具備相應的 QEMU／libvirt 權限時，可用命令管理 VM；不能假設小華可代點 virt-manager。只想測 Windows App，可改在 Windows 客體內授權小華；測 EFI 冷開機、換媒體或還原快照時，仍需要宿主端操作。沒有遠端存取也能驗證：由 Mark 執行指令並傳回日誌。 |

### 請小華建立 Linux VM 時要提供什麼

不用先寫安裝步驟。說明要用哪台宿主、要測的功能和允許的操作；若專案指定 Ubuntu 22.04、24.04 或其他發行版，也請一併註明。沒有指定時，小華依目標選版本。

| 驗證目標 | 建議環境 |
| --- | --- |
| 一般 Linux 建置或單元測試 | 先用現有雲端 Debian；如果需要驗特定發行版或版本，再建對應 VM。 |
| 命令列工具或服務 | 用目標發行版的 Server VM，通常不需桌面環境。 |
| 驗證 Electron／LVGL 等 App 的視窗和操作 | 用目標發行版的 Desktop VM；另確認有可用的桌面觀察或操作方式。 |

> 用已連線的 Linux 主機，建一台 Ubuntu 24.04 Desktop VM 測 Electron 的 Linux 套件。先唯讀檢查 KVM 和磁碟；需要安裝套件前先問我。

## 日後驗證專案時要確認的事項

| 項目 | 需確認的資訊 |
| --- | --- |
| 專案／版本 | GitHub 倉庫、branch／commit／tag，或指定測試套件。 |
| 環境 | 目標 OS、VM 或實機、需要的工具與預先設定。做驅動測試前保留可還原的基準。 |
| 驗收 | 哪個功能、如何觸發、預期結果、要保留哪些日誌或輸出。 |
| 範圍 | 只測、可安裝測試包，或可改哪些檔案。不要在聊天貼密碼、金鑰或私密憑證。 |
