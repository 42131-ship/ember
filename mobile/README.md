# 余烬 · 城南电台

当前版本为 0.5.0。这是使用 Godot 4.7.2 制作的横屏单机安卓 Demo。用编辑器导入同目录的 project.godot，运行主场景 campaign.tscn。安卓调试包面向 Android 7.0 及以上的 ARM64 设备。

## 游玩

在加油站发电机旁与值班电台交互，占领据点。每班从超市、公寓、便利店、诊所或路障带回规定的记录。标准模式还需完成至少两项巡查，分别可以护送居民、维修中继或回收燃料。不同班次的呼叫地点会变化。线路和天线位置可在行囊的值守记录中查看。

每个标准班次的时间标尺为十二分钟，车队从夜间开始监听；若错过最初的开窗，频道会继续开放。三个班次均结束后进入结局。快速模式使用九十秒的时间标尺，巡查选做。菜单暂停街区时间。每个容器只可搜一次；物资分布由本周目的种子、物资短缺、昼夜和稀有物累计情况决定。

手机左手移动、右手拖动视角，右下角按钮用于交互、攻击和闪避。步枪支持按住射击。行囊可更换武器、使用或抛出物品，回到油站能交存资源、交接领队、补充携带弹药。电脑使用 WASD 行走、鼠标转动、左键攻击、E 交互、空格闪避、Tab 打开行囊。

受伤或感染严重后会倒地。同行者赶到身边时可用交互施救。每班的首次救援使用同行人的随身急救包，再次救援消耗药品。倒地时间耗尽后永久失联，剩余幸存者继续值守。全员失联时进入失败结局。

搜刮、交班等关键操作会保存，街区内每十二秒及切至后台也会保存。标题的「继续上次值守」恢复本机进度。重新开始周目会要求确认。

## 0.5.0 城南街坊

沿街新增十二栋封闭店屋。地标、任务容器和巡查沿用原有标识，旧档首次继续时从油站接班。人物的头部裁片和来源随 Blender 源文件保存在 art/blender。越肩距离随武器变化，目标名称对应实景店招。[试玩记录与后续优先级](../docs/街坊试玩.md)

## 0.4.0 电台界面

标题使用油站实景，行囊、名册、据点、事件与结局使用同一套电台刻度与列表按钮。探索时保留本班目标和方位。受击、出手、近敌警觉与危急伤情会显示生命、感染和装备。靠近物品后，右下按钮给出搜寻、接听或开关门等动作；搜寻条跟随容器的实际进度。背包左侧可以对照五种资源的随身与据点库存。

安卓返回键和桌面 Esc 从物品详情返回背包，再返回行囊。街区按 Tab 打开行囊。系统切至后台会暂停并保存。当前真机验收项目与工程入口见[移动端交接](../docs/移动端交接.md)。

## 资产迭代

0.3.0 的建筑以设计文档第 7、25、26 章为参照。油站、百货、公寓、便利店、卫生站和道班分别使用独立的建筑模型。建筑、街道设施、植被和新人物保存在 `art/blender/street.blend`。可在 Blender 中打开检查，材质用到的图像已经内嵌。

街区共用表面、印刷图集及授权来源位于 `mobile/assets/street`。Godot 通过模型内的表面名绑定共享材质。需要重新导出本轮资产时，使用下面的 MCP 命令。普通编辑和运行游戏直接使用源码包附带的模型及材质。

```powershell
python art/blender/build_district_mcp.py --collection street --blender "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
```

art/blender/district.blend 保留本次的城郊模型，art/blender/service_door.blend 保留可动门。运行时使用 mobile/assets 下的 GLB（二进制 glTF）文件。编辑现有源文件后可直接导出相应模型。

Windows 上的批量生成入口是 art/blender/build_district_mcp.py。使用安装 blender-mcp 与 Python MCP SDK 的解释器，传入本机 blender.exe 的路径。工作流会启动专用 Blender 实例，经 MCP（模型上下文协议）的标准输入输出连接本机插件，确认场景后重建模型，读回场景并关闭专用实例。重建会写回 district.blend 和对应 GLB，应先保存手工修改的版本。Blender 5.2.2、blender-mcp 1.9.4 和对应的 blender_mcp 插件已在本机验证。

```powershell
python art/blender/build_district_mcp.py --blender "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
```

## 验证与导出

从源码包根目录执行。将 godot 替换为本机 Godot 4.7.2 可执行文件。

```powershell
godot --headless --path mobile --import
godot --headless --path mobile --fixed-fps 60 --script res://tests/field_interface.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/campaign_features.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/campaign_run.gd
godot --headless --path mobile --fixed-fps 60 --script res://tests/campaign_run.gd -- --standard
godot --headless --path mobile --export-debug Android "D:/build/Ember-Demo.apk"
```

导出前安装与 Godot 相同版本的安卓导出模板，在编辑器中配置 Java 和 Android SDK，并选择已存在的输出目录。当前调试包沿用包名 org.ember.mobile.preview。
