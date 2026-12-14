# 城南电台 0.8.0 · Godot 移动工程

用 Godot 4.7.2 的 Project Manager（项目管理器）选择 Import（导入），打开本目录的 `project.godot`，按 F5 启动 `res://story.tscn`。运行全程离线。

| 操作 | 手机横屏 | 桌面 |
| --- | --- | --- |
| 移动、转向 | 左侧摇杆、右侧滑动 | WASD、鼠标 |
| 交互 | 靠近后点亮起的动作按钮 | E |
| 放轻脚步 | 轻推摇杆 | Shift |
| 暂停、重试、回看对话 | 右上「暂停」 | Esc 或 Tab |
| 模拟触控布局 | 已启用 | F2 |

故事在每一步完成后记录检查点。离开到标题后，从「剧情模式」继续。剧情与旧街坊原型使用独立存档。编辑器可单独打开 `campaign.tscn` 并按 F6 运行街坊原型。

## 构建与验证

以下命令从仓库根目录执行。将 `godot` 换成本机 Godot 4.7.2 可执行文件，先在编辑器配置同版本 Android 导出模板、Java 17 和 Android SDK（安卓开发工具包）。目标目录需已存在。

```powershell
godot --headless --path mobile --import
godot --path mobile
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- standard
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- easy
godot --headless --path mobile --fixed-fps 60 --script res://tests/story_walk.gd -- survival
godot --headless --path mobile --export-debug Android "D:/build/Ember-Story-0.8.0.apk"
```

剧情测试用触控点按、移动与画面提供的方向，依次完成 27 步，覆盖中途续档与篇末重读。详见[当前版交接](../docs/移动端交接.md)。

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
