# 在原生 Ubuntu 或 WSL2 建立 Windows 11 測試 VM

本指南建立一台可供 [ACPI RAM Disk 唯讀驗證](README.md) 使用的 Windows 11 x64 客體。兩條路線都使用 **QEMU、OVMF（UEFI）、虛擬 TPM 2.0、獨立虛擬磁碟**。建議先用原生 Ubuntu；若手邊只有 Windows 主機，先檢查 WSL2 能不能使用 KVM。

## 1. 依主機選擇路線

### A. 原生 Ubuntu（建議）

在 Ubuntu 終端機安裝工具：

```bash
sudo apt update
sudo apt install qemu-kvm libvirt-daemon-system libvirt-clients virt-manager ovmf swtpm swtpm-tools
sudo usermod -aG libvirt,kvm "$USER"
```

登出桌面再登入，確認：

```bash
id -nG
ls -l /dev/kvm
virsh -c qemu:///system list --all
virt-manager -c qemu:///system
```

- 找不到 `/dev/kvm`：先確認主機韌體已開啟 CPU 虛擬化（Intel VT-x／AMD SVM），再確認 KVM 驅動有載入。
- 權限不足：確認重新登入後已加入 `libvirt`、`kvm` 群組。若 `virsh` 無法連線，先排查本機 libvirt 服務，不要把 virt-manager 一律改用 root 啟動。
- `virsh` 顯示空清單屬正常，代表目前還沒有 VM。

### B. Windows 11 主機上的 WSL2 Ubuntu

1. 在 **Windows PowerShell** 執行 `wsl -l -v`，確認 Ubuntu 的 `VERSION` 為 `2`。若需要明確啟用巢狀虛擬化，在 `%UserProfile%\.wslconfig` 合併下列設定，不要刪掉其他設定或重複建立區段：

   ```ini
   [wsl2]
   nestedVirtualization=true
   ```

   有修改時先存好工作，再執行 `wsl --shutdown` 並重新開啟 Ubuntu。這個指令會停止所有執行中的 WSL 發行版。

2. 在 **WSL Ubuntu** 裡做不掛磁碟的 KVM 冒煙測試：

   ```bash
   sudo apt update
   sudo apt install qemu-system-x86
   ls -l /dev/kvm
   timeout 5s qemu-system-x86_64 -machine q35,accel=kvm \
     -m 512 -nodefaults -display none -S
   echo $?
   ```

   - 回傳 `124` 且沒有 KVM 錯誤：QEMU 初始化後暫停，直到被 `timeout` 停止。可以繼續安裝工具；這不是 Windows 開機測試。
   - `Permission denied`：先檢查 `/dev/kvm` 權限與 `kvm` 群組。若不是權限問題，核對 Windows／WSL 版本、巢狀虛擬化與核心支援。
   - 沒有 `/dev/kvm` 或 KVM 初始化失敗：QEMU 可用 TCG 軟體模擬，但反覆冷開機通常更慢。建議改用原生 Ubuntu 跑客體，WSL2 只用於建置；不要把 KVM 失敗誤當成探針失敗。

3. KVM 測試通過後，確認 WSL Ubuntu 的 PID 1 是 systemd（`ps -p 1 -o comm=`）。若不是，在 `/etc/wsl.conf` 合併 `[boot]` 與 `systemd=true`，再從 Windows 執行 `wsl --shutdown` 並重開。接著執行路線 A 的套件安裝和群組設定；重新開啟 WSL 工作階段後再跑 `virsh` 和 `virt-manager`。
4. virt-manager 的 GUI 可透過 WSLg 顯示。若無法開啟視窗，先檢查 [WSLg 的條件](https://learn.microsoft.com/zh-tw/windows/wsl/tutorials/gui-apps)。VM 記憶體要留在 WSL 實際可用的範圍內（`free -h`），並為 Ubuntu 本身保留空間。建議把 VM 磁碟放在 WSL 的 Linux 檔案系統，不要放在 `/mnt/c`。

## 2. 安裝 Windows 11（兩條路線共用）

1. 從 [Microsoft 官網](https://www.microsoft.com/software-download/windows11) 下載 **Windows 11 x64 ISO**。在 virt-manager 新增 VM，選「本機安裝媒體」及 ISO。
2. 建議配置 **4 vCPU、8 GiB RAM、80 GiB 虛擬磁碟**。使用新的虛擬磁碟檔，不選主機的實體磁碟。勾選「安裝前自訂設定」。
3. 確認機型為 **Q35**，韌體為 **UEFI（OVMF，支援 Secure Boot）**，不要用 Legacy BIOS。若精靈未自動加入 TPM，選「新增硬體 → TPM」，設定 **Emulator、CRB、2.0**。第一輪可把系統磁碟匯流排設成 **SATA**，不用另載入 VirtIO 儲存驅動。
4. 開始安裝。完成後卸載 ISO，將客體完整關機，再從虛擬磁碟冷開機一次。在客體執行 `msinfo32` 確認「BIOS 模式」為 UEFI，再執行 `tpm.msc` 確認 TPM 規格版本 2.0。
5. 保留可還原的乾淨基準。若 VM 設定不支援快照，關機後做離線備份，包含虛擬磁碟、VM 設定、UEFI NVRAM 和 vTPM 狀態。

## 3. 接上唯讀驗證

Windows 能冷開機只代表 **VM 建置完成**，不代表探針通過。接著依 [探針 README](README.md#windows-vm-驗收待實跑) 準備測試 FAT 磁碟、符合測試韌體簽章政策的 EFI App、已簽署的 KMDF 測試套件，以及 WinDbg。

| 本輪 | UEFI Shell | Windows 預期 |
| --- | --- | --- |
| Good | 執行 `RmMarker-good.efi` 一次 | `RamMarker` 啟動，日誌出現 `PASS marker matched` |
| BadMarker | 執行 `RmMarker-bad.efi` 一次 | 裝置被枚舉，但驅動因 `reject marker mismatch` 拒絕啟動 |
| NoTable | 不執行 EFI App | 不枚舉該測試裝置，沒有探針日誌 |

**每輪從冷開機開始。** Good／BadMarker 執行 EFI App 後，在**同一次開機**接著啟動 Windows Boot Manager，中間不能重開機。不要把原始 AML 樣板用 QEMU `-acpitable` 注入。測試簽署、韌體設定與核心偵錯只在隔離 VM 內處理，不要修改實體機的安全設定。

[`verify-vm.ps1`](verify-vm.ps1) 不會自動啟動 VM，也不會比對實體位址。Good 組還應核對本輪實際載入的 `RDMARK01` SSDT：將 `_CRS` 的記憶體資源與 Windows 指派給驅動的資源比對。**本文件是操作指南，不是 Windows VM 實跑報告。**

## 參考資料

- [Ubuntu：Libvirt 與 KVM](https://ubuntu.com/server/docs/libvirt/)
- [Ubuntu：在 KVM 上建立 Windows 11](https://wiki.ubuntu.com/Setup_Windows_11_on_KVM_with_support_for_WSL2)
- [Microsoft：Windows 11 VM 需求](https://learn.microsoft.com/en-us/windows/whats-new/windows-11-requirements)
- [Microsoft：WSL 進階設定](https://learn.microsoft.com/zh-tw/windows/wsl/wsl-config)
- [Microsoft：WSL 上使用 systemd](https://learn.microsoft.com/zh-tw/windows/wsl/systemd)
- [QEMU：KVM 與 TCG](https://www.qemu.org/docs/master/system/introduction.html)
