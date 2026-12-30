<div align="center">

# TigerCursor

**橘福福住进你的 Mac 菜单栏。**<br>
鼠标挪一点，她转头看。鼠标跑远了，她才迈开步子追。

<img src="docs/tail.gif" width="680" alt="橘福福正面、侧面与背面的弧形摆尾演示">

**macOS 14+ · Apple Silicon · v0.1.1 · 免费同人项目**

[下载 v0.1.1](https://github.com/YZLSHAKE/TigerCursor/releases/tag/v0.1.1)　·　[安装教程](#安装教程)　·　[更新亮点](#v011-更新亮点)　·　[赞赏支持](#赞赏支持)　·　[反馈问题](https://github.com/YZLSHAKE/TigerCursor/issues)

</div>

## 桌面上的小动作

| 轻移鼠标，单独转头 | 停下来，看看她在做什么 |
| :---: | :---: |
| ![小幅移动时独立转头](docs/look.gif) | ![橘福福的待机动作](docs/idle.gif) |

- **360° 跟随与多屏自适应**　俯视角 3D 角色会随指针方向转身，自适应所在显示器 60–120Hz 刷新率；菜单栏可随时切换 42、58、76 pt 三种大小。
- **独立耳朵、物理尾巴与 14 种动作**　两只耳朵可分开抖动，三关节阻尼弹簧尾巴随动作惯性摆动；支持左键拍爪、右键挥手、中键欢呼、滚轮划爪、拖拽及多种闲置小动作。
- **小鱼干指针**　用鱼嘴尖对准目标。暂停、换到其他伙伴或正常退出时自动恢复原来的箭头。

## v0.1.1 更新亮点

- **3D 渲染大幅提速**：优化正交 Z-Buffer 增量光栅化、凸球查表背面剔除与脏包围盒描边，并打通停步后尾巴弹簧回摆阶段的身体缓存——桌面行走渲染提速约 **2×**，尾巴回摆提速近 **16×**。
- **静置画质与内存优化**：分离桌面（144px）与预览区（288px）静置帧缓存，消除静/动切换时的描边粗细跳变；关闭控制台后自动释放图鉴缩略图与 3D 缓存，常驻内存约 15 MiB。
- **交互与稳定性修复**：修复控制台动作页首行按钮与分组栏重叠、切回橘福福预览状态未重置、减弱动画模式下小幅转向未及时刷新、闲置直接拖拽唤醒延迟，以及重复运行构建脚本时未清理旧产物目录的问题。

## 安装教程

正式版提供**源码构建包**。需要 Apple 芯片的 Mac、macOS 14 或更高版本，以及一份原版 PawCursor 2.4.1。无需购买或注册 TigerCursor 账号。

1. 下载 [PawCursor 2.4.1 官方 Mac 版](https://github.com/miniongk/PawCursor/releases/tag/v2.4.1)，选择 `PawCursor-2.4.1-macOS-Universal.dmg`，把 `PawCursor.app` 拖到「应用程序」。先退出正在运行的 PawCursor 或 TigerCursor。
2. 打开「终端」，运行 `xcode-select --install`。如果已安装开发者工具，可跳过这一步。首次安装请等系统完成后再继续。
3. 下载 [TigerCursor-0.1.1-source.zip](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.1.1/TigerCursor-0.1.1-source.zip)，在「下载」文件夹中双击解压。打开终端执行以下命令。

```bash
cd "$HOME/Downloads/TigerCursor-0.1.1" &&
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

## 赞赏支持

本项目所有功能完全免费。如果喜欢这只橘福福，欢迎点一颗 **Star** 支持；也可以通过下方二维码自愿赞赏维护者：

| 微信赞赏 | 支付宝 |
| :---: | :---: |
| <img src="docs/sponsor-wechat.png" alt="微信赞赏码" width="180"/> | <img src="docs/sponsor-alipay.png" alt="支付宝赞赏码" width="180"/> |

## 致谢与许可

基于 [miniongk/PawCursor 2.4.1](https://github.com/miniongk/PawCursor/tree/0236e48e322750044bd30c6d6495fae18587d5a6) 独立维护。本仓库提供修改后的 macOS 原生客户端源码，运行依赖上游引擎。下载包不含上游应用、其角色资源或可选 2D 图集。请勿转发包含这些素材的本地构建产物。

代码遵循 [MITNC-1.0](LICENSE)，请保留完整许可文本，尤其是第 2 条排除条款。素材范围见 [NOTICE.txt](NOTICE.txt)。橘福福来自《绝区零》。本项目为非官方、非商业同人创作，与游戏官方及上游项目无隶属关系。角色及相关素材的权利归各自权利人所有，代码许可不授予第三方角色使用权。
