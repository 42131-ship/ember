# 城南电台 · 最后一次发射

商店上传选 `taptap_512.png`，需要更大尺寸时用 `signal_1024.png`。两张均为无字、直角、满版 RGB 方图。`icon_proof.png` 是对照页，右侧从左至右为圆形、圆角矩形、超椭圆和水滴；底部按原像素展示 48 和 32 px。查看细节时用 100% 缩放。

从仓库根目录执行，使用 Python 3.12、Pillow 12.3.0 和 NumPy 2.3.5。几何、色板、纸纹与烟尘均来自脚本，预览页标注用 Pillow 内置字体。无需外部图片、在线生成或 Godot。

```sh
python art/signal/render_icon.py --check  # 内存重绘，核对磁盘上 8 张 PNG 及遮罩
python art/signal/render_icon.py          # 覆盖再生这 8 张 PNG，不修改配置
```

应用资源单独放在 `mobile/assets/signal/`。Godot 用 `app_256.png`，Android 常规图用 `main_192.png`。自适应三层各为 432×432：`adaptive_background_432.png` 是天光、落日与远处残楼；`adaptive_foreground_432.png` 是倾斜塔体、断缆、布条、碎石与火星；`adaptive_monochrome_432.png` 是可按 Alpha 着色的纯白塔形。需要在游戏 UI 中去掉透明边时，单色层可裁中心 `Rect2(84, 84, 264, 264)`。

Android 预览以 108 dp 画布、中心 72 dp 可视窗、直径 66 dp 的安全圆为准。塔身和单色完整轮廓均检查到抗锯齿边缘。电缆、近处废墟与火星刻意伸出窗口，供桌面视差和裁切使用。脚本还比较叠合图与商店图，在小图检查单色轮廓八连通、钢架与近邻背景的灰度差和红色盲模拟下的局部亮度比。以上是构图回归检查，不代表某款手机桌面的实测结果。
