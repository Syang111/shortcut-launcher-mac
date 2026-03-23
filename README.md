# ShortcutLauncher

Spotlight 风格的 macOS 快捷键搜索器。按下热键，输入关键词，立刻看到对应快捷键。

- 项目主页: https://github.com/Syang111/shortcut-launcher-mac
- 下载地址: https://github.com/Syang111/shortcut-launcher-mac/releases

## 一个 20 秒就能理解的故事

你在开会时想截图，突然忘了是 `Shift+Command+4` 还是别的组合。
按下 `Control+Space`，输入“截图”，马上看到结果，不需要切浏览器查教程，也不打断当前工作流。

这就是 ShortcutLauncher 的目标: 把“想不起来快捷键”的中断成本降到最低。

## 1 分钟上手

1. 在 Releases 下载最新 `ShortcutLauncher-macOS.dmg`。
2. 双击打开 dmg。
3. 把 `ShortcutLauncher.app` 拖到 `Applications`。
4. 打开应用后，菜单栏会出现 `⌘` 图标。
5. 按 `Control+Space` 呼出搜索框，输入 `copy` 或 `截图` 试试。

如果第一次打开被系统拦截:
- Finder 里右键应用 -> `打开`
- 或去 `系统设置 -> 隐私与安全性` 放行

## 运行效果（示意）

![Open panel](docs/screenshots/01-open-panel.svg)
*按下热键后，先出现单行搜索框。*

![Search results](docs/screenshots/02-search-results.svg)
*输入关键词后，结果列表展开，可直接用 `↑/↓` 切换。*

![Single result](docs/screenshots/03-single-result.svg)
*只有一条结果时，行高会放大，快捷键信息完整可读。*

## 日常怎么用

- 呼出: `Control+Space`
- 关闭: `Esc`
- 选中上一条/下一条: `↑` / `↓`
- 光标左右移动: `←` / `→`
- 也可点菜单栏 `⌘` -> `Open Search`

支持中英文混合搜索、模糊匹配、拼音/别名提示词匹配（通过 `hints`）。

## 你可以自定义什么

### 1) 修改呼出热键

文件:
- `~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json`

示例:

```json
{"toggleHotkey":"Control+Space"}
```

说明:
- 保存后通常会自动生效（不需要重启）
- 配置无效时会保留上一次可用热键

### 2) 添加你自己的快捷键

文件:
- `~/Library/Application Support/com.shiyang.shortcut-launcher/shortcuts.user.json`

推荐最简结构（4 个字段）:

```json
[
  {
    "app": "macOS",
    "action": "Capture Selected Area",
    "shortcut": "Shift+Command+4",
    "hints": ["截图", "screen capture", "jie tu"]
  }
]
```

字段说明:
- 必填: `app`, `action`, `shortcut`
- 可选: `hints`（建议填，能显著提高命中率）
- 历史字段 `tokens` 仍兼容读取，但建议统一改为 `hints`
- 从菜单 `Open User Shortcuts` 打开文件时，会自动规范成简化结构

## 菜单项说明

- `Open Search`: 打开/关闭搜索框
- `Open User Shortcuts`: 打开用户快捷键文件
- `Open Settings File`: 打开设置文件
- `Diagnostics`: 查看最近诊断信息
- `Quit`: 退出应用

## 常见问题

### 为什么按热键没有反应？
- 先确认应用已启动（菜单栏有 `⌘` 图标）
- 检查 `settings.json` 的热键写法是否正确
- 若热键和其他软件冲突，换一个组合键

### 可以直接执行命令吗？
当前版本是“纯查询型”。它负责快速查找快捷键，不执行动作。

### 内置数据够不够？
内置是高频常用集。你可以在 `shortcuts.user.json` 中持续补充自己的软件习惯。

## 说明

当前 README 的配图为示意图。后续可替换为真实运行截图（同文件名即可无缝替换）。
