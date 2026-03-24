# ShortcutLauncher

Spotlight 风格的 macOS 快捷键索引器。  

你在开会时想截图，突然忘了是 `Shift+Command+4` 还是别的组合。
按下 `Option+Space` 唤醒 ShortcutLauncher，输入“截图”，马上看到结果，不需要切浏览器查教程，也不打断当前工作流。

这就是 ShortcutLauncher 的目标: 把想不起来快捷键的中断成本降到最低。

- 项目主页: https://github.com/Syang111/shortcut-launcher-mac
- 下载地址: https://github.com/Syang111/shortcut-launcher-mac/releases

## 1 分钟上手

1. 在 Releases 下载最新 `ShortcutLauncher-macOS.dmg`。
2. 双击打开 dmg。
3. 把 `ShortcutLauncher.app` 拖到 `Applications`。
4. 打开应用后，菜单栏会出现 `⌘` 图标。
5. 按 `Option+Space` 呼出搜索框，输入 `copy` 或 `截图` 试试。

如果第一次打开被系统拦截，这是 macOS 对未公证应用的正常提示，不代表应用损坏：
- Finder 里右键 `ShortcutLauncher.app` -> `打开`
- 弹窗里再次点 `打开`
- 或去 `系统设置 -> 隐私与安全性` 放行

## 运行效果（示意）

![Open panel](docs/screenshots/01-open-panel.svg)
*按下热键后，先出现单行搜索框。*

![Search results](docs/screenshots/02-search-results.svg)
*输入关键词后，结果列表展开，可直接用 `↑/↓` 切换。*

![Single result](docs/screenshots/03-single-result.svg)
*只有一条结果时，行高会放大，快捷键信息完整可读。*

## 怎么用

- 呼出搜索: `Option+Space`
- Quick Actions: `Control+Option+Space`
- 关闭: `Esc`
- 选中上一条/下一条: `↑` / `↓`
- 也可点菜单栏 `⌘` -> `Open Search`

打开搜索框后，光标会自动落在输入框里。
打开 `Quick Actions` 后，焦点也会直接在面板里，可以马上用键盘操作。

如果菜单栏图标被别的 App 挤掉了，可以按 `Control+Option+Space` 打开 `Quick Actions`。
里面提供：
- `Open Search`
- `Open User Shortcuts`
- `Open Settings File`
- `Diagnostics`
- `Quit`

支持中英文混合搜索、模糊匹配、拼音/别名提示词匹配（通过 `hints`）。

## 你可以自定义什么

### 1) 修改呼出热键

推荐方式:
- 菜单栏 `⌘` -> `Open Settings File`（会自动创建默认文件）

文件路径:
- `~/Library/Application Support/shortcut-launcher/settings.json`
- 等价绝对路径示例: `/Users/<你的用户名>/Library/Application Support/shortcut-launcher/settings.json`

示例:

```json
{
  "toggleHotkey":"Option+Space",
  "quickActionsHotkey":"Control+Option+Space"
}
```

说明:
- `~` 代表当前登录用户的 Home 目录，不是作者电脑路径
- 保存后通常会自动生效（不需要重启）
- 配置无效时会保留上一次可用热键
- 如果你从未改过设置，应用默认热键就是 `Option+Space`
- `quickActionsHotkey` 用来呼出备用操作面板，默认是 `Control+Option+Space`

### 2) 添加你自己的快捷键

推荐方式:
- 菜单栏 `⌘` -> `Open User Shortcuts`（会自动创建用户文件并打开）

文件路径:
- `~/Library/Application Support/shortcut-launcher/shortcuts.user.json`
- 等价绝对路径示例: `/Users/<你的用户名>/Library/Application Support/shortcut-launcher/shortcuts.user.json`

从菜单栏点击 `Open User Shortcuts` 后添加条目，就可以加入自己经常忘的快捷键。也可以让 AI 按下面格式批量补充。

首次创建该文件时，应用会自动写入一份“内置快捷键集合”作为默认数据，方便你直接在此基础上改。
之后应用搜索时只读取这一个用户文件，所以你删掉某条默认快捷键后，它也不会再从内置数据里回来。

```json
[
  {
    "app": "macOS",
    "action": "Capture Selected Area",
    "shortcut": "Shift+Command+4",
    "hints": ["截图", "screen capture", "jie tu"]
  },
  {
    "action" : "New Window",
    "app" : "Ghostty",
    "hints" : [
      "new window",
      "open window",
      "terminal window",
      "cmd n",
      "新建窗口",
      "打开窗口",
      "终端窗口"
    ],
    "shortcut" : "Command+N"
  }
]
```

字段说明:
- 必填: `app`, `action`, `shortcut`
- 可选: `hints`（建议填，能提高命中率）
- 中文英文都支持

## 菜单项说明

- `Open Search`: 打开/关闭搜索框
- `Open User Shortcuts`: 打开用户快捷键文件
- `Open Settings File`: 打开设置文件（搜索热键和 Quick Actions 热键）
- `Diagnostics`: 查看最近诊断信息
- `Quit`: 退出应用

## 常见问题

### 为什么按热键没有反应？
- 先确认应用已启动（菜单栏有 `⌘` 图标）
- 检查 `settings.json` 的热键写法是否正确
- 若热键和其他软件冲突，换一个组合键

### 菜单栏图标太多，看不到 ShortcutLauncher 怎么办？
- 先按 `Option+Space` 直接打开搜索
- 如果你需要打开设置文件或用户快捷键文件，按 `Control+Option+Space` 打开 `Quick Actions`
- 也可以用 Spotlight 搜索并重新打开 `ShortcutLauncher`


### 内置数据够不够？
内置是高频常用集。你可以在 `shortcuts.user.json` 中持续补充自己的软件习惯。
