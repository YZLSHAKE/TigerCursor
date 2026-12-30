<div align="center">

<img src="docs/TigerCursor.png" width="124" alt="TigerCursor 图标">

# TigerCursor

**免费、轻量、可扩展的 macOS 桌面伙伴与自定义鼠标指针工具。**

**v0.2.1 · macOS 14+ · Apple Silicon · 独立应用**

[下载正式版 DMG (v0.2.1)](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.1/TigerCursor-0.2.1-arm64.dmg)　·　[安装说明](#安装)　·　[自定义导入](#自定义导入)　·　[反馈问题](https://github.com/YZLSHAKE/TigerCursor/issues)

</div>

TigerCursor 是一款原生独立的 macOS 桌面陪伴与鼠标美化应用，无需依赖其他软件，下载即用。内置多款实时 3D 渲染桌面伙伴与可替换鼠标指针，并开放**用户自定义导入**，你可以随时将自己喜欢的角色图片、动图或鼠标图标带到桌面上。后续版本还将持续扩充更多内置角色与指针样式。

## 控制台界面

![TigerCursor 控制台](docs/Studio.png)

启动或再次双击应用会打开控制台，也可随时通过菜单栏图标进入「打开控制台」。点击「启用并回到桌面」恢复陪伴并收起窗口；直接关闭窗口则保留当前状态。

## 可替换的伙伴角色

目前内置 **3 组 / 4 款** 实时 3D 伙伴，并支持无上限导入个人自定义角色（后续将持续更新更多内置角色）：

| 角色分组 | 款式 / 特点 | 支持动作与特性 |
| --- | --- | --- |
| **橘福福** | 3D 俯视角角色（可 360° 转身） | 独立双耳轻抖、物理弹簧摆尾、挥手/歪头/拍爪等 14 种动作 |
| **猫咪** | 双花色可切换：**黑白「芝麻」** / **纯黑「墨团」** | 踩奶、洗脸、弓背伸腰、揣手打盹，远距离自动蓄力扑跳 |
| **柴犬** | **「年糕」** | 低头嗅闻、邀玩鞠躬、握手、摇卷尾、吐舌喘气等 14 种动作 |
| **自定义角色** | 用户自由导入本地图片 / 动图 | 支持 PNG / GIF / WebP / JPG，自动附带跟随弹跳、转向与互动反应 |

所有伙伴均支持：
- **三档体型**：小号（42 pt）、中号（58 pt）、大号（76 pt），自由切换并自动记住。
- **两种陪伴方式**：
  - **智能陪伴（默认）**：小幅移动指针时留在原地不遮挡操作，移远片刻后再跟上，拖拽时自动暂缓追逐。
  - **贴身跟随**：实时紧跟指针移动。
- **低功耗原生渲染**：纯原生 Objective-C 软渲染与缓存优化，桌面渲染单帧耗时低于 0.5 ms，屏幕休眠时自动暂停渲染。

## 可替换的鼠标指针样式

| 指针样式 | 说明 |
| --- | --- |
| **系统箭头** | 保持 macOS 默认系统鼠标指针 |
| **小鱼干** | 内置趣味指针，点击热点位于鱼嘴尖 |
| **自定义指针** | 导入任意本地透明背景图片（推荐 PNG）替换系统箭头，点击热点位于图标左上角 |

> 暂停陪伴、切回系统箭头或正常退出应用时，系统指针会自动恢复为原来的箭头。

## 自定义导入

无需修改代码，直接在应用内即可完成导入并持久保存：

- **导入自定义角色**：打开控制台「伙伴」页，点击右侧 **`导入角色`** 卡片（或菜单栏「导入自定义角色…」），选择本地 `PNG`、`GIF`（支持多帧动图）、`WebP` 或 `JPG` 文件即可立即生效；选中自定义角色后可在右上角随时删除。
- **导入自定义指针**：打开控制台「指针」页，点击 **`导入指针`** 卡片或下方「导入自定义指针图片…」（或菜单栏「指针 → 导入自定义指针…」），选择本地图片即可启用，也支持随时更换或清除。

## 安装

1. 如正在运行旧版 TigerCursor 或其他全局指针工具，请先从菜单栏正常退出。
2. 下载 [TigerCursor-0.2.1-arm64.dmg](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.1/TigerCursor-0.2.1-arm64.dmg)（校验见 [SHA256SUMS.txt](https://github.com/YZLSHAKE/TigerCursor/releases/download/v0.2.1/SHA256SUMS.txt)），打开后将 `TigerCursor.app` 拖入「应用程序」。
3. 从「应用程序」启动即可使用。

> 本地构建使用临时签名，未经 Apple 公证，首次打开如遇系统拦截，请核实来源后在「系统设置 → 隐私与安全性」中允许打开（参考 [Apple 安全说明](https://support.apple.com/zh-cn/102445)）。全局鼠标指针替换依赖 macOS 私有接口，系统更新可能影响兼容性；如遇强制退出导致指针残留，注销并重新登录 macOS 即可恢复。
>
> 可通过应用内「设置 → 检查更新…」手动检查 GitHub 正式版，程序不会自动后台下载安装。

<details>
<summary>从源码构建与自测</summary>

在配有 Xcode Command Line Tools 的 Apple Silicon Mac 上运行：

```bash
bash build.sh
bin/TigerCursor.app/Contents/MacOS/TigerCursor --self-test
```

制作 DMG 需安装 `dmgbuild`：

```bash
dmgbuild -s dmg.py TigerCursor TigerCursor-0.2.1-arm64.dmg
```

</details>

## 来源与许可

本项目为独立维护的免费开源软件，自早期原型分离重写菜单栏宿主、控制台界面、多角色引擎与构建流程，最初灵感与部分代码源自 [miniongk/PawCursor 2.4.1](https://github.com/miniongk/PawCursor/tree/0236e48e322750044bd30c6d6495fae18587d5a6)。

程序代码遵守 [MITNC-1.0](LICENSE)（含第 2 条排除条款），完整声明见 [NOTICE.txt](NOTICE.txt)。部分内置同人角色（如《绝区零》橘福福）为非官方、非商业同人创作，相关角色权利归各自权利人所有，代码许可不授予第三方角色使用权。
