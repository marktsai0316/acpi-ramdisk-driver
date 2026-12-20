# Status｜交給 Codex 的起點

日期：2026-12-21（台灣）。公開 main 最後核對為 `1301f2dfe4405bf4a02cb94c45cdd03f0740ccd9`；未檢查任何本機未提交變更。

| 項目 | 狀態 | 證據／邊界 |
|---|---|---|
| Python 模擬 | 已交付、歷史 11 項通過 | `0732cec`；Linux Python 3.12、合成樣本。 |
| PowerShell 模擬 | 已交付、歷史 12 項通過 | `2b08e7b`；[GitHub Actions](https://github.com/marktsai0316/acpi-ramdisk-driver/actions/runs/50234887798) 三個 PowerShell 平台工作皆成功。舊 README 的「尚未驗證」不代表這次 CI 沒跑；不是 KMDF 驗證。 |
| VM marker | 程式已交付、宿主測試通過 | `68b2935` 原型、`32c311e` 更新 `ACPI\GBT5566`；x64 交叉建置、ACPICA 與替身測試。這不是 Windows guest 通過。 |
| VM 建立 | 指南已提交，Windows VM 就緒未確認 | `1301f2d` 是文檔提交。先確認工具與 ISO；上一次已見 KVM，但工具和 ISO 未備妥，不能當成最新本機稽核。 |
| Windows guest／Same Page | 尚未看到實跑證據 | Good、BadMarker、NoTable 未完成；驗收方法見 [verification.md](verification.md)。 |
| 正式產品 | 未實作 | 固定磁碟、真正格式化、Service、S4 備份／還原。 |

## 下一次交接

1. 先在實際工作電腦檢查 OS、架構、HEAD、未提交檔案和 VM／WDK／WinDbg 就緒狀態。
2. 先回報可執行的最小驗收流程和缺項；先不改程式。
3. 經核准後完成 VM 唯讀三案，依日誌及資源證據決定是否達到同頁關卡。
4. 之後才提固定磁碟介面的修改範圍和 diff；S4 只在明確決定失敗政策並建立可驗證的電源協調後實作。

本目錄僅整理公開文件，不包含程式變更或原始私人計畫。
