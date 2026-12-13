# 星露谷钓鱼 · Pixel Fishing

[作品主页](https://dalanhu.github.io/Pixel-Fishing/) · [在线试玩](https://dalanhu.github.io/Pixel-Fishing/play/) · [76 秒演示](https://dalanhu.github.io/Pixel-Fishing/demo.mp4) · [下载 Windows x64](https://dalanhu.github.io/Pixel-Fishing/#windows)

![游戏实录封面](docs/cover.png)

个人开发、AI 辅助的 2D 像素休闲钓鱼游戏。使用 Godot 4.7.2 Standard 与 GDScript 制作。独立作品，与《星露谷物语》无官方关联。视频使用预设鱼种与奇遇的演示存档。

## 如何开始

浏览器横屏打开试玩，或解压 Windows 版后运行游戏。点击或按空格抛竿，等浮漂剧烈摆动时收竿。遇到挣扎时按住收线，张力过高时松开。Esc 返回。网页存档与 Windows 版独立。

## 设计与实现

- [钓鱼流程](scenes/lakeside.gd) 管理等待、咬钩、挣扎和结算。打开菜单暂停本竿，抛竿时锁定装备、时段与天气。
- [鱼种配置](scenes/fishing_catalog.gd) 管理 3 个地点、12 种鱼、鱼饵权重和 6 种挣扎曲线。[个人纪录](scenes/catch_records.gd) 分别记录最长与最重个体。
- [渔村](scenes/village.gd) 支持多条委托并行推进。[湖畔家园](scenes/homestead.gd) 将图鉴、码头建设与水族箱关联。
- [成就](scenes/achievement_catalog.gd) 记录 24 项目标，支持旧档回算和称号。[存档](scenes/save_slots.gd) 支持三档独立备份。

![水族箱](docs/aquarium.gif)

## 源码运行

从仓库根目录导入 project.godot，按 F5。网页导出预设采用单线程模式，附带精简的中文字体。修改中文文案时请补充所需字形。docs 为静态发布目录，Windows 与压缩后的引擎文件分段存放。重新导出 Web 时请改用空白目标目录，以免覆盖分段加载逻辑，测试脚本位于 tests。可用 Godot 命令行运行以下内存测试。

~~~text
godot --headless --path . --script res://tests/strategy.gd
godot --headless --path . --script res://tests/achievements.gd
godot --headless --path . --script res://tests/catch_records.gd
~~~

## 素材说明

- 音乐 [Carefree](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1400037) 由 Kevin MacLeod (incompetech.com) 创作，采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，演示视频使用节选混音。
- [Kenney Pixel UI](assets/ui/KENNEY-LICENSE.txt) · CC0
- [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 字体子集 · [SIL OFL](assets/OFL.txt)
