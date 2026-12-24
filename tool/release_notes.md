## 本次修复

- 修复进入和退出账户、同步任务编辑页及远程文件浏览器时背景短暂变色、闪烁的问题。Windows 和 Ubuntu 直接切换内容，保留主窗口的配色和透明度。
- 打开编辑页时直接显示账户、存储桶和任务配置，恢复任务草稿时也不再短暂显示空表单。
- Android 保留系统返回手势，普通页面切换时不再叠加额外的背景色。

## 下载

| 平台 | 安装方式 |
| --- | --- |
| Windows x64 | 下载 Setup.exe 安装，或完整解压 Portable.zip 后运行 osssync.exe。 |
| Windows MSIX | 首次使用时，将本页的 OSS-Sync-Windows-Signing.cer 导入本地计算机的“受信任人”证书库，然后打开 MSIX。 |
| Android | 下载 APK 安装。v1.0.17 起使用项目专用发布签名。若已安装使用旧调试签名的版本，请先记录账户和同步任务配置，再卸载旧版并安装 APK。 |
| Ubuntu amd64 | 在下载目录运行 `sudo apt install ./osssync_*_amd64.deb`，随后从应用菜单打开 OSS Sync。 |
