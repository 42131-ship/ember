# 城南电台 0.8.0 · Godot 移动工程

工作区包含 [0.8.1 首批修复与验证记录](../docs/0.8.1-首批验证.md)、[0.8.2 成品推进与无尽原型说明](../docs/0.8.2-成品推进与无尽原型.md)（封面、图标与 18 张桌面实图入口），以及[2026-12-18 首轮真机实跑记录](../docs/真机验收-2026-12-18.md)（2602BRT18C / Android 17 的 15 张截图、性能采样、bug 台账）。当前沿用 0.8.0 的版本配置和存档格式，真机仅走了局部流程，未发布新包。

用 Godot 4.7.2 的 Project Manager（项目管理器）选择 Import（导入），打开本目录的 `project.godot`，按 F5 启动 `res://story.tscn`。运行全程离线。

| 操作 | 手机横屏 | 桌面 |
| --- | --- | --- |
| 移动、转向 | 左侧摇杆、右侧滑动 | WASD、鼠标 |
| 交互 | 靠近后点亮起的动作按钮 | E |
| 放轻脚步 | 轻推摇杆 | Shift |
| 暂停、重试、回看对话 | 右上「暂停」 | Esc 或 Tab |
| 模拟触控布局 | 已启用 | F2 |

故事在每一步完成后记录检查点。离开到标题后，从「剧情模式」继续。读取到备份时菜单会说明来源；提示尚未保存时，先别退出游戏。通关后可重听最后五句，不重复记录进度。剧情与旧街坊原型使用独立存档。编辑器可单独打开 `campaign.tscn` 并按 F6 运行街坊原型。

标题现已开放「无尽模式」：选择「接起第一通呼救」从完全爆发后第一天开始，或继续原有独立进度。前三天沿用城南街坊原型；第四天起会有「外线」在指定站点的开摊窗口出现，在地址见面菜单或来信摘要里查看地点、剩余时间与可做的选择。空手、带同行、带三轮能带回的量不同，修复电工与救伤员会消耗随身物资或增加当晚饭量。当前外线是文字/菜单交互原型，没有独立的新模型。存档为 `user://ember_endless_v1.cfg`，与剧情档隔离。

百货后仓：离开罐头会停手，回来后重新计时。油站：绕到轮椅后扶住把手，先正对外门推入，再沿路标转向营业室。松脱后回到把手后重新扶住。

## 构建与验证

以下命令从仓库根目录执行。将 `godot` 换成本机 Godot 4.7.2 可执行文件。运行和无头测试不需要 Android 工具链。

```powershell
godot --headless --path mobile --import
godot --path mobile
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_save.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_actions.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_ground.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_touch.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- standard
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- easy
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- survival
godot --headless --path mobile --fixed-fps 60 --quit-after 200000 --script res://tests/endless_play.gd
godot --headless --path mobile --fixed-fps 60 --quit-after 200000 --script res://tests/endless_convoy.gd
godot --headless --path mobile --fixed-fps 60 --quit-after 200000 --script res://tests/endless_entry.gd
```

剧情走查用触控点按、虚拟摇杆与画面提供的方向完成 27 步，逐步从磁盘校验进度，覆盖重建场景续档与篇末重听。存档测试会特意触发一次写入失败警告。详见[当前版交接](../docs/移动端交接.md)。

只在需要本地调试包时，先在编辑器配置同版本 Android 导出模板、Java 17 和 Android SDK，选一个已存在且与旧包分开的输出目录：

```powershell
godot --headless --path mobile --export-debug Android "D:/build/Ember-Story-local-debug.apk"
```

## Blender 资产

游戏直接使用已导入的 GLB（二进制三维模型）。重建时用 Blender 5.2.2、`blender-mcp`、Blender 相应插件和 Python MCP（模型上下文协议）客户端。下列命令会覆盖各自的可编辑场景和导出模型。

```powershell
$blender = "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"
foreach ($collection in "street","quarter","survivors","neighbours","refuge","story") {
    python art/blender/build_district_mcp.py --collection $collection --blender $blender
    if ($LASTEXITCODE -ne 0) { throw "建模导出失败 $collection" }
}
```

旧街坊原型的物资以[物资工作簿](../docs/物资与搜点概率表.xlsx)为源，使用 `python art/import_supplies.py` 生成游戏数据。剧情搜到的罐头是写入剧本的固定物件。
