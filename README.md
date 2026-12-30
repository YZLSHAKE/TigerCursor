<div align="center">

<img src="docs/TigerCursor.png" width="124" alt="TigerCursor 爪印与指针图标">

# TigerCursor

**鼠标轻轻一动，桌面伙伴就有回应。**

**v0.2.0 · 免费 · macOS 14+ · Apple Silicon · 独立应用**

[直接下载 DMG (v0.2.0)](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.0/TigerCursor-0.2.0-arm64.dmg)　·　[安装说明](#安装)　·　[赞赏支持](#赞赏支持)　·　[反馈问题](https://github.com/YZLSHAKE/TigerCursor/issues)

</div>

TigerCursor 是一款独立维护的 macOS 桌面伙伴应用，无需安装 PawCursor，开箱即用。鼠标挪一点，伙伴会转头看你；移得远一些，它就跑着跟上；停下来工作时，它会自己找点乐子，偶尔歪头、摆尾，或安静地打个盹。

## 控制台

![TigerCursor 伙伴页](docs/Studio.png)

启动或再次双击应用就会显示控制台，也可以从菜单栏的爪印选择「打开控制台」。点击「启用并回到桌面」会恢复陪伴并关闭控制台；直接关闭窗口则保留当前暂停状态。

- **伙伴**　内置 **橘福福**、**猫咪**（黑白「芝麻」/ 纯黑「墨团」双花色）和 **柴犬「年糕」**，选择伙伴和三档体型会自动保存。把鼠标移到左侧预览区，伙伴会跟着走，点击可以互动。
- **动作**　点击任意动作查看 3D 实时演示，也可以从菜单栏的「动作」让桌面上的伙伴直接做出 14 种专属动作。
- **指针**　自由切换系统箭头或小鱼干指针。
- **设置**　暂停陪伴、手动检查更新、访问 GitHub 或查看微信和支付宝赞赏码。

## 陪伴方式与步态

- **智能陪伴 / 贴身跟随**：在「伙伴」页底部切换。默认的「智能陪伴」下，鼠标小幅移动时伙伴会留在原地；鼠标移远一会儿后，柴犬约等 0.36 秒、橘福福约等 0.55 秒、猫约等 0.78 秒再追上，拖拽时暂缓追逐。选择「贴身跟随」可随时切回紧跟模式。
- **自适应步态与猫咪远跳**：伙伴根据实际移动速度动态调整步频与步幅；两种猫咪花色在桌面上追赶远距离光标时会自动蓄力、腾空扑跳并落地（系统开启「减少动态效果」时自动关闭远跳）。
- **低功耗 3D 软渲染**：纯原生 Objective-C 软渲染引擎与物理尾巴缓存，桌面行走渲染耗时不足 0.5 ms，闲置摆尾自动命中身体 Z-Buffer 缓存，屏幕休眠时自动暂停渲染。

## 桌面互动

| 轻移鼠标，单独转头 | 停下来，看看她在做什么 |
| :---: | :---: |
| ![小幅移动时独立转头](docs/look.gif) | ![橘福福的待机动作](docs/idle.gif) |

- **360° 跟随与互动**：点击、拖动、滚轮滚动都会触发不同反馈，闲置时随机触发小动作，静止 18 秒后进入打盹。
- **小鱼干指针**：点击位置在鱼嘴尖；暂停陪伴、切回系统箭头或正常退出时自动恢复原指针。

## 安装

1. 如正在运行旧版 TigerCursor 或其他全局指针工具，请先正常退出。
2. 下载 [TigerCursor-0.2.0-arm64.dmg](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.0/TigerCursor-0.2.0-arm64.dmg)（校验文件见 [SHA256SUMS.txt](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.0/SHA256SUMS.txt)），打开后将 `TigerCursor.app` 拖进「应用程序」。无需安装 PawCursor。
3. 从「应用程序」打开，在菜单栏点击爪印即可切换伙伴、体型、14 种动作、小鱼干指针、暂停与手动检查更新。

> 本地构建使用临时签名，未经 Apple 公证，首次打开可能受系统限制。请先核实来源并阅读 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。全局指针功能依赖 macOS 私有接口，系统升级可能影响兼容性；暂停或正常退出可恢复先前箭头，若强制退出后指针残留，可注销后重新登录 macOS。
>
> 手动检查更新会查询 `YZLSHAKE/TigerCursor` 的 GitHub Releases，程序不会自动下载安装更新。独立版不附带上游 PawCursor 的动物库、音效或伙伴包导入功能。

<details>
<summary>从源码构建与自测</summary>

在配有 Xcode Command Line Tools 的 Apple Silicon Mac 上执行以下命令。自测需图形登录会话，不修改系统指针。

```bash
bash build.sh
bin/TigerCursor.app/Contents/MacOS/TigerCursor --self-test
```

制作 DMG 需安装 `dmgbuild`：

```bash
dmgbuild -s dmg.py TigerCursor TigerCursor-0.2.0-arm64.dmg
```

</details>

## 赞赏支持

本项目所有功能完全免费。如果喜欢这几位桌面小伙伴，欢迎点一颗 **Star** 支持；也可以通过下方二维码自愿赞赏维护者：

| 微信赞赏 | 支付宝 |
| :---: | :---: |
| <img src="docs/sponsor-wechat.png" alt="微信赞赏码" width="180"/> | <img src="docs/sponsor-alipay.png" alt="支付宝赞赏码" width="180"/> |

## 来源与许可

独立维护的非官方同人作品。自 TigerCursor v0.1.0 分离角色渲染、运动和手动更新代码，重写菜单栏宿主、控制台界面、指针图形和独立构建流程。原项目基于 [miniongk/PawCursor 2.4.1](https://github.com/miniongk/PawCursor/tree/0236e48e322750044bd30c6d6495fae18587d5a6)。保留 [LICENSE](LICENSE) 及 [NOTICE.txt](NOTICE.txt) 全文，程序遵守 MITNC-1.0，包括第 2 条排除条款。未附带上游程序与美术资源。橘福福源自《绝区零》，角色相关权利归各自权利人所有，代码许可不授予第三方角色权利。
