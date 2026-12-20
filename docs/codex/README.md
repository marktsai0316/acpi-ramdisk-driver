# ACPI RAM Disk Driver｜AI Coding 文件包

**用途：**讓 Codex 從目前的原型接手，先核對需求與 Windows VM 驗收，不把候選方案當成既定規格。本目錄是可公開的文件摘要，不替換原始私人 plan.md。

- [公開程式碼基準](https://github.com/marktsai0316/acpi-ramdisk-driver/tree/1301f2dfe4405bf4a02cb94c45cdd03f0740ccd9)：main 最後核對為 `1301f2d`，最新變更僅新增 Ubuntu VM 指南。
- 需求來源：私人／RAM Disk／plan.md，0.1 Draft，需求日期 2026-12-18，§13 為狀態補充。若文件包與原始需求或 Mark 的新決議衝突，停下來列差異，不自行選邊。

| 檔案 | 用途 |
|---|---|
| [AGENTS.md](AGENTS.md) | 編碼前的確認門檻、作業邊界與交付格式 |
| [plan.md](plan.md) | 已確認需求、待決策規格與開發關卡 |
| [architecture.md](architecture.md) | 目前可驗證的原型、目標架構和責任分界 |
| [verification.md](verification.md) | 可執行的現有測試、VM 驗收矩陣和通過條件 |
| [status.md](status.md) | 已完成、證據、未完成與下一步 |

## 給 Codex 的第一則訊息

> 在本機開啟 acpi-ramdisk-driver，閱讀附件內的 AGENTS.md、plan.md、architecture.md、verification.md 和 status.md。先唯讀確認 HEAD、工作區、現有測試及 Windows x64 VM／QEMU／OVMF／WDK／WinDbg 是否就緒；回報缺項和 Good／BadMarker／NoTable 驗收步驟。目前只盤點，不改程式、不安裝驅動。先提範圍，等我明確同意再實作或變更環境。不得擅自 Commit、Push、開 PR、刪檔或公開這套文件。

若 repo 已有 README 或 AGENTS.md，先讀現有版本，不要以本包覆寫。可將文件附在 Codex 對話；若要讓 Codex 自動讀本包 AGENTS.md，可先比對既有內容，再由 Mark 決定是否放到本機 repo 根目錄。不要將私人需求原稿或其他未經批准的文件納入公開提交。
