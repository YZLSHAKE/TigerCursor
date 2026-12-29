<div align="center">

# TigerCursor

**橘福福住进你的 Mac 菜单栏。**<br>
鼠标挪一点，她转头看。鼠标跑远了，她才迈开步子追。

<img src="docs/tail.gif" width="680" alt="橘福福正面、侧面与背面的弧形摆尾演示">

**macOS 14+ · Apple Silicon · 免费同人项目**

[下载 v0.1.0](https://github.com/YZLSHAKE/TigerCursor/releases/tag/v0.1.0)　·　[安装教程](#安装教程)　·　[反馈问题](https://github.com/YZLSHAKE/TigerCursor/issues)

</div>

## 桌面上的小动作

| 轻移鼠标，单独转头 | 停下来，看看她在做什么 |
| :---: | :---: |
| ![小幅移动时独立转头](docs/look.gif) | ![橘福福的待机动作](docs/idle.gif) |

- **360° 跟随**　俯视角 3D 角色会随指针方向转身。可以在菜单栏切换 42、58、76 pt 三种大小。
- **独立耳朵和尾巴**　两只耳朵能分开抖动，翘起的尾巴随动作左右摆动。
- **小鱼干指针**　用鱼嘴尖对准目标。暂停、换到其他伙伴或正常退出时恢复原来的箭头。

## 安装教程

首版提供**源码构建包**。需要 Apple 芯片的 Mac、macOS 14 或更高版本，以及一份原版 PawCursor 2.4.1。无需购买或注册 TigerCursor 账号。

1. 下载 [PawCursor 2.4.1 官方 Mac 版](https://github.com/miniongk/PawCursor/releases/tag/v2.4.1)，选择 `PawCursor-2.4.1-macOS-Universal.dmg`，把 `PawCursor.app` 拖到「应用程序」。先退出正在运行的 PawCursor 或 TigerCursor。
2. 打开「终端」，运行 `xcode-select --install`。如果已安装开发者工具，可跳过这一步。首次安装请等系统完成后再继续。
3. 下载 [TigerCursor-0.1.0-source.zip](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.1.0/TigerCursor-0.1.0-source.zip)，在「下载」文件夹中双击解压。打开终端执行以下命令。

```bash
cd "$HOME/Downloads/TigerCursor-0.1.0" &&
bash macos/Scripts/tiger.sh "/Applications/PawCursor.app" &&
open -R "$PWD/bin/TigerCursor.app"
```

4. Finder 会选中刚生成的 `TigerCursor.app`。把它拖到「应用程序」并打开。从菜单栏选择「橘福福」，在控制台的「指针」页选择小鱼干。

> 解压到其他位置时，请把第一行的路径换成实际目录。构建脚本会验证并复制原版应用，再替换副本中的原生客户端并进行本地临时签名。原版应用保持不变。此版本未经过 Apple 公证。

## 更新和退出

在菜单中手动检查更新，或查看 [最新正式版](https://github.com/YZLSHAKE/TigerCursor/releases/latest)。有新版本时，请先退出旧版，再按新版本说明重新构建并替换应用。程序不会自动下载安装更新。

如需卸载，从菜单栏正常退出后，将 TigerCursor.app 移到废纸篓。全局指针依赖 macOS 私有接口，系统升级可能影响兼容性。请避免同时使用其他指针工具。若强制退出后指针残留，可注销并重新登录 macOS。

<details>
<summary>开发者测试</summary>

退出桌宠，在图形登录会话中进入已构建的项目根目录，运行以下命令。

```bash
mkdir -p bin/qa
PAW_QA_DIR="$PWD/bin/qa" bin/TigerCursor.app/Contents/MacOS/PawCursor --smoke-test
bin/TigerCursor.app/Contents/MacOS/PawCursor --stress-test
```

</details>

## 致谢与许可

基于 [miniongk/PawCursor 2.4.1](https://github.com/miniongk/PawCursor/tree/0236e48e322750044bd30c6d6495fae18587d5a6) 独立维护。本仓库提供修改后的 macOS 原生客户端源码，运行依赖上游引擎。下载包不含上游应用、其角色资源或可选 2D 图集。请勿转发包含这些素材的本地构建产物。

代码遵循 [MITNC-1.0](LICENSE)，请保留完整许可文本，尤其是第 2 条排除条款。素材范围见 [NOTICE.txt](NOTICE.txt)。橘福福来自《绝区零》。本项目为非官方、非商业同人创作，与游戏官方及上游项目无隶属关系。角色及相关素材的权利归各自权利人所有，代码许可不授予第三方角色使用权。
