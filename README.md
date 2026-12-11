# Beyond the Stars, Home · 归途：星海彼端

A single-player sci-fi action platformer. Play as Lin Yuan, a maintenance worker on X–17, and trace a message from his missing mother to an abandoned dock and a ship called the *Swallow*.

《归途：星海彼端》是一款单人科幻动作平台游戏。玩家扮演 X–17 的维修工林远，循着母亲留下的讯息，在第九船坞找到归燕号。

## Projects · 工程目录

| Directory | Contents |
| --- | --- |
| [`game/`](game/) | Standalone Godot project for macOS and Windows / 桌面端独立工程 |
| [`web-game/source/`](web-game/source/) | Standalone Godot project for browsers / 网页端独立工程 |
| [`web-game/prepare-release.py`](web-game/prepare-release.py) | Prepares a fresh Web export for static hosting / 网页发布后处理脚本 |

Each project includes its own runtime assets, localization, and regression tests.
两套工程各自包含运行所需的素材、中英文本和回归测试。

## Run and export · 运行与导出

1. Open `game/project.godot` or `web-game/source/project.godot` in Godot 4.7.2. After assets import, press **F5** to start the game from the title screen.
2. For a build, install the matching Godot export templates and select the existing **macOS**, **Windows Desktop**, or **Web** preset in the corresponding project. Serve browser exports over HTTP or HTTPS.
3. To compress and prepare a fresh browser export, run `python3 web-game/prepare-release.py web-game/dist` from the repository root. The export directory must contain the freshly exported `index.html`, `index.js`, and `index.wasm`.

在 Godot 4.7.2 中打开所需目录的 `project.godot`。素材导入后按 **F5** 从主菜单启动。安装匹配版本的导出模板后，在相应工程里选择 macOS、Windows Desktop 或 Web 预设。网页导出需通过 HTTP 或 HTTPS 提供。

## Asset credits · 素材鸣谢

Third-party media retain their respective licenses. The background music is “Tech Talk” by Jason Shaw (Audionautix), licensed under CC BY 4.0. It was converted for in-game playback and loops with a fade-in.

- [Desktop asset credits](game/Asset%20Credits.md) · [Web asset credits](web-game/source/Asset%20Credits.md)
- [Music source](https://audionautix.com/free-music/techno) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- [Noto Sans SC font license](game/art/prologue/NotoSansSC-OFL.txt)
