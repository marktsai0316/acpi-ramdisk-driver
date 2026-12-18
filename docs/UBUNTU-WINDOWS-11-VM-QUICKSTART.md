# Ubuntu 建立 Windows 11 VM：逐步準備指南

在已連線的 **Ubuntu 24.04 原生主機**上，先安裝虛擬化工具，再下載 Microsoft 官方 Windows 11 Enterprise 評估版 ISO。**不用自己建立 VM**；兩項準備完成後，請小華接著建置。

## 1. 安裝虛擬化工具

在 Ubuntu 主機按 `Ctrl+Alt+T` 開啟終端機，貼上以下指令後按 Enter：

```bash
sudo apt-get update &&
sudo apt-get install --no-remove qemu-system-x86 qemu-utils libvirt-daemon-system libvirt-clients virtinst virt-manager ovmf swtpm swtpm-tools
```

看到 `[sudo] password` 時，在 Ubuntu 終端機輸入有 `sudo` 權限的帳號密碼。輸入時不會顯示任何字元，這是正常的。若安裝程式問是否繼續，輸入 `y` 再按 Enter。等終端機回到命令提示字元，並確認沒有錯誤再往下做。**不要在聊天提供密碼。**

想確認工具裝好了，可執行下列指令；每項都應顯示一個路徑：

```bash
for tool in qemu-system-x86_64 qemu-img virsh virt-install swtpm; do
  command -v "$tool" || printf '缺少：%s\n' "$tool"
done
```

## 2. 下載 Windows 11 評估版 ISO

1. 在同一台 Ubuntu 主機開啟 [Microsoft Evaluation Center](https://www.microsoft.com/en-us/evalcenter/download-windows-11-enterprise)，依頁面提示完成登記。

2. 在 **Chinese (Traditional)／繁體中文** 那一列，選 **ISO – Enterprise download** 的 **64-bit edition**。不要選旁邊的 **Enterprise LTSC** 欄。

3. 存到 Ubuntu 的「下載」資料夾，等瀏覽器顯示下載完成，並確認檔名以 `.iso` 結尾。**不用解壓，也不用上傳到聊天。** Microsoft 提供的是 90 天評估版。

## 3. 請小華接著建立 VM

兩項都完成後，保持 Ubuntu 主機在線並回覆「好了」。如果 ISO 存在別處，附上檔案路徑即可。小華會檢查安裝媒體和 KVM 啟動，建立使用 OVMF（UEFI）、虛擬 TPM 2.0 與獨立虛擬磁碟的 VM，再回報是否到達 **Windows 安裝畫面**。不改宿主 BIOS、不重啟宿主、不把實體磁碟交給 VM。Windows 安裝條款與登入由你處理；到達安裝畫面不代表 Windows 已安裝。

## 卡住時怎麼辦

| 情況 | 怎麼做 |
| --- | --- |
| `sudo: a password is required` | 在 Ubuntu 本機終端機執行步驟 1，依提示輸入密碼。 |
| 套件安裝失敗 | 把終端機最後幾行錯誤貼給小華，不要貼密碼。 |
| ISO 尚未下載完 | 等瀏覽器顯示完成，不要把部分下載檔交給小華。 |
| Linux 主機離線 | 先打開主機並重新連線，再請小華繼續。 |
