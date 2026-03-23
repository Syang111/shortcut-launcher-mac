# ShortcutLauncher（macOS 快捷键检索）

一个面向 macOS 的快捷键查询工具：按下热键呼出搜索框，输入关键词（支持模糊匹配），立即查看快捷键列表。

项目地址：

- https://github.com/Syang111/shortcut-launcher-mac
- Releases 下载页：https://github.com/Syang111/shortcut-launcher-mac/releases

## 下载安装（给最终用户）

1. 打开 Releases 下载页，下载最新 `ShortcutLauncher-macOS.dmg`。
2. 双击打开 dmg 安装盘。
3. 将 `ShortcutLauncher.app` 拖到 `Applications`。
4. 从“应用程序”中打开 `ShortcutLauncher`，菜单栏出现 `⌘` 图标后即可使用。

首次打开如果出现系统安全提示：

- 在 Finder 中右键 `ShortcutLauncher.app` -> `打开`。
- 或到 `系统设置 -> 隐私与安全性` 里允许打开。

## 如何使用

- 默认呼出热键：`Control + Space`
- 也可点击菜单栏 `⌘` 图标后选择 `Open Search`
- 搜索框中输入关键词，例如：
  - `copy`
  - `cmd c`
  - `截图`
- 键盘操作：
  - `↑ / ↓`：切换结果
  - `Esc`：关闭搜索框
  - `← / →`：在输入框内移动光标

## 菜单功能

点击菜单栏 `⌘` 图标可以看到：

- `Open Search`：打开/关闭搜索框
- `Open User Shortcuts`：打开用户快捷键文件
- `Open Settings File`：打开设置文件
- `Diagnostics`：查看最近错误与诊断信息
- `Quit`：退出应用

## 自定义配置

### 1) 自定义呼出热键

配置文件路径：

- `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json`

示例：

```json
{"toggleHotkey":"Control+Space"}
```

说明：

- 修改后会自动热更新（通常不需要重启应用）
- 如果配置值无效，应用会保留上一次可用热键

### 2) 自定义快捷键数据

用户数据文件路径：

- `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`

最简可用格式（推荐）：

```json
[
  {
    "app": "macOS",
    "action": "Capture Selected Area",
    "shortcut": "Shift+Command+4"
  },
  {
    "app": "Safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "hints": ["close tab", "关闭标签页", "guan bi biao qian ye"]
  }
]
```

说明：

- 必填字段：`app`、`action`、`shortcut`
- 可选字段：`hints`（建议填写，可提高搜索命中率）
- `id` 不需要填写，应用会自动生成稳定 ID
- 兼容旧字段：历史 `tokens` 仍可读取，建议新配置统一改成 `hints`
- 从菜单 `Open User Shortcuts` 打开文件时，会自动把旧结构规范为简化结构（仅保留上述字段）
- 保存有效 JSON 后会自动重载
- 如果 JSON 无效，应用会继续使用最近一次有效数据

## 已知说明

- 当前内置数据集比较小，建议结合 `shortcuts.user.json` 扩展常用快捷键。
- 当前版本是“纯查询型”工具，`Return` 不触发执行动作。

## 发布打包（给维护者）

仓库内置一键打包脚本，会生成可分发 dmg（拖拽安装）：

```bash
./scripts/package-dmg.sh
```

输出文件：

- `dist/ShortcutLauncher-macOS.dmg`

该包默认未做 Developer ID 签名和公证。如果用于公开分发，建议后续补充签名与 notarization 流程。
