# 城南电台 0.7.0 移动工程

用 Godot 4.7.2 的 Import（导入）选择同目录的 `project.godot`，打开后按 F5 启动 `res://campaign.tscn`。运行不依赖联网、外部服务或建模软件。根目录的 `ember-demo/` 和 `unreal/` 是早期原型。

## 首班指南

1. 先选「快速值守」。走到油站发电机旁，按「电台」，选「接通电台，领取值班绷带」。从西侧绕过修车铺，去兴隆百货。可走前门，也可沿东墙到卸货巷，用绷带包住铁罐或冒险弄响它。
2. 在收银台查配给单，再去康宁社区卫生站查分诊簿。室内纸张只有近处、未遮挡时才有提示。门前的「值班栏」可花更长时间补查。空仓也能继续主线。
3. 找吃的要看货架、篮底、衣袋，靠近并朝向物件。点按快翻需约 1.1 秒，按住轻翻约 2.4 秒，轻翻松手会中止。翻找时受击、闪避、离开或打开菜单均会中断。一次搜点最多出一件。背包满时可以换出旧物，也能原地留下新物，腾空后再来。
4. 点「地图」查看自己走过的路。问号只给出大致方向。点问号或对应的声音行，选择自己去、派人、记下或忽略。同行人到达后有短暂召回机会，受伤后须在 35 秒内靠近救援。楼上活动时同行人在一楼接应。
5. 与油站电台或据点物资点交互，自动交存口粮、药品、零件、燃料、弹药和指定留存物。背包物品可放入两格随身位，街区左侧可直接查看。大型衣物占背包两格。交班前可在「幸存者名册」里指定一人优先吃饭。其余人按缺餐情况分配，连续缺餐会影响移动。
6. 首班护送居民回电台可增加两份口粮。第二班可用饮水换两份口粮，代价是同伴整班外出。夜间监听开放后回台提交记录，决定是否为门外人开门。第三班结束会结算人员与经历。

标准每班以 720 秒为时间标尺，三班分别要找 2、3、4 份记录，每班还需完成两项巡查。三次呼叫从班次开始、第 4 分钟、第 8 分钟起开放，之前的任务仍能补做。收齐记录且处境安全时，电台可推进至下一条呼叫。监听从本班时间的 86% 开始，条件齐全时可消耗一份燃料提前呼叫。快速值守每班 90 秒，巡查选做，时间届满后在外逗留有额外危险。

## 输入和存档

| 动作 | 手机横屏 | 电脑 |
| --- | --- | --- |
| 移动、转向 | 左侧拖动、右侧滑动 | WASD、单击捕获鼠标后移动 |
| 调查、交互 | 右侧动作键，长按轻翻 | E，长按轻翻 |
| 聚焦、轻步 | 按住「聚焦」可拖动转向，配合移动 | 鼠标右键，Shift 轻步 |
| 换肩、地图 | 「换肩」「地图」 | Q、M |
| 行囊、逐层返回 | 右上「行囊」、安卓返回键 | Tab、Esc |
| 随身物品 | 左侧对应物品名 | 1、2 |
| 防身、闪避 | 右下两键 | 鼠标左键、空格 |

桌面按 F2 切换触控布局。「行囊」中的「画面与镜头」可以单独调节两档跟随视距、肩位与两种灵敏度。省电档关闭实时日照阴影、雨滴与浮尘，在移动端降低三维渲染分辨率并限至每秒 30 帧。

倒地后须等同行人接近再按「求救」。同伴调查期间无法就地救援。每班每位同伴首次施救使用随身急救包，其后需要药品。失联会失去领队携带的物资，由其余人接班。全部失联即失败。

街区每 12 秒及重要交互时自动保存，退到后台时暂停并保存。「保存并回到标题」可手动退出。旧版本首次继续时会从油站进入新街区，历史物品超出容量时进入据点暂存。请先保留原存档，避免把唯一进度交给调试版本。

## 从源码重建

仓库根目录下运行。将 `godot` 换成本机 Godot 4.7.2 的可执行文件。导出前配置同版本 Android（安卓系统）导出模板、Java 和 Android SDK（安卓开发工具包），确保目标文件夹已存在。

```powershell
godot --headless --path mobile --import
godot --path mobile
godot --headless --path mobile --export-debug Android "D:/build/Ember-District-0.7.0.apk"
```

物资数据以 [工作簿](../docs/物资与搜点概率表.xlsx) 为源。安装 Python 和 openpyxl 后，运行 `python art/import_supplies.py` 再执行抽样测试。背包图集由 `art/field_items.py` 生成，店牌与污迹由 `art/blender/prepare_quarter.py` 生成，需要 Pillow、NumPy 和可用中文字体。普通运行直接读取现成文件。

### Blender 建模

本地使用 Blender 5.2.2、blender-mcp 1.9.4、对应插件和 Python MCP（模型上下文协议）客户端。脚本启动独立场景，通过本机连接生成模型，并读回确认。输出会覆盖对应的可编辑文件和 GLB（二进制三维模型），手工编辑过源文件时先保存副本。重建街道和无骨骼人物后，按顺序生成室内陈设与绑定角色。

```powershell
$blender = "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"
python art/blender/build_district_mcp.py --collection street --blender $blender
python art/blender/build_district_mcp.py --collection quarter --blender $blender
python art/blender/build_district_mcp.py --collection survivors --blender $blender
godot --headless --path mobile --import
```

对应文件是 `art/blender/street.blend`、`quarter.blend`、`survivors.blend`。可动门保存在 `service_door.blend`。详见[人物与动作来源](../art/blender/人物素材.md)和[表面来源](assets/street/SOURCES.md)。

### 回归测试

```powershell
$cases = "smoke","field_interface","campaign_features","quarter_routes","watch_access","market_routes","camera_sound","recon_routes","campaign_run"
foreach ($case in $cases) {
    godot --headless --path mobile --fixed-fps 60 --script "res://tests/$case.gd"
    if ($LASTEXITCODE -ne 0) { throw "未通过 $case" }
}
godot --headless --path mobile --fixed-fps 60 --script res://tests/campaign_run.gd -- --standard
godot --headless --path mobile --fixed-fps 60 --script res://tests/campaign_run.gd -- --seed=7214
godot --headless --path mobile --script res://tests/supply_contract.gd -- --full
```

使用图形窗口运行 `res://tests/visual_walk.gd` 或 `res://tests/recon_routes.gd` 时，可在 `--` 后传入一个已存在的绝对目录保存截图。测试使用独立临时存档。测试目录从安卓导出中排除。实际覆盖项和真机清单见[开发交接](../docs/移动端交接.md)。
