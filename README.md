# CarPlay+

适用于 Volvo SPA Sensus 车机（IHU 3.2）的仪表主页应用：**CarPlay 和 Android Auto 全屏显示**（748 × 856 像素，原厂为 748 × 480），主页带 S60 立体车模、天气、油价和车况。只用车机本身，不需要转接盒或第二台电脑。

本项目是 [Lysview](https://github.com/Zephyre195/lysviewv2.0)（作者 Zephyre195）的修改版。

> [!CAUTION]
> **安装非官方软件可能永久损坏车机。** 本软件按现状提供，不作任何担保，风险自负。
> 2.4.0 在一辆 S60 上试过，**基本能运行，但发现了一些问题**；之后的修改还没有在真车上验证。首次使用请在停车状态下进行。

> [!IMPORTANT]
> 本项目与 Volvo、Apple、Google **没有任何关联**，也**不包含、不提供任何 Volvo VBF 文件或固件**。按下文打包出的 VBF 只含本应用。

## 功能

* **CarPlay** 全屏显示，最高每秒 60 帧
* **Android Auto** 有线连接（来自 aaayd 的 Android Auto+）
* **3D 车模**：拖动可旋转，可切换前 3/4、正侧、正前、后 3/4、正后视角；点「行驶」显示车轮转动和气流动画
* **车况**：车门、尾门、车窗、胎压、续航里程，车门未关或胎压低时提醒
* **天气**：中国气象局 GRAPES 模型（经 Open-Meteo），含逐小时和未来 3 天预报
* **油价**：按所选城市所在省份显示 92#、95#、89# 汽油和 0# 柴油，联网自动更新
* 中英文界面（默认中文），明暗外观可跟随车辆，五种按键颜色

## 与原版 Lysview 的区别

修改时间：2026 年 12 月至 2027 年 1 月。

* 应用改名为 CarPlay+，更换图标
* 主页按新设计重做：3D 车模、天气和油价标签、CarPlay、Android Auto 与续航卡片、车况概览
* 增加中文界面
* 天气改用中国气象局模型
* 英国加油站油价改为所选城市所在省份的最高零售限价（联网更新）
* 删除新闻、维基百科、浏览器和关灯游戏
* 取消开机欢迎动画

## 需要什么

* 配备 **IHU 3.2** 车机的 Volvo，iPhone 用户需车辆已开通 CarPlay；安卓用户需支持 Android Auto 的手机。车机上的 CarPlay 程序版本与本应用不匹配时，应用不做任何改动，并给出提示。
* IHU 3.0 车机请看 [Lysview for IHU 3.0](ihu30/README.md)（原版，测试阶段）。

## 用 Homebrew 安装（推荐）

车上装有 [Homebrew](https://github.com/aaayd/SPAppstore)（aaayd 开发的车机应用商店）时：

1. 如果以前用 U 盘装过 Lysview，先从车机上删掉。
2. 在 Homebrew 中打开 **Repositories** → **Add repository**，输入 `tianshanxing57-ux/VolvoSensus-Carplay_plus`。
3. 打开 **Apps**，选择 **CarPlay+** 的最新版本，点 **Install**。

注意：

* CarPlay+ 与原版 Lysview、QwenPlay 使用同一个应用编号，车上只能有其中一个。建议移除原版的仓库源，避免被它的更新覆盖。
* 清单里的 [Lysview CarPlay](carplay/README.md) 和 Lysview for IHU 3.0 是原版应用，本项目未修改。不要和 CarPlay+ 同时安装。

## 用 U 盘安装

需要一个 **FAT32** 格式的 U 盘，以及一台装有 Python 3.9 或更新版本、能联网的电脑。

在项目目录中运行：

```sh
pip install ziglang pillow certifi
python build.py usb AA
```

生成的文件是 `build/usb/CarPlay_v2.4.0.vbf`。

`AA` 是版本字母（两个大写字母）。车机会跳过已经装过的字母，所以**每次打包都要用更靠后的字母**（`AB`、`AC` ……）。

1. 把 `.vbf` 文件复制到 U 盘**根目录**，删掉 U 盘里其他 `.vbf` 文件。
2. U 盘插入车机，车机会提示 **Gracenote** 更新，这就是本应用，点安装。
3. 安装完成后保持 U 盘插着，锁车等待 **4–5 分钟**。
4. 解锁并开机，在应用列表中确认出现 **CarPlay+**，然后拔出 U 盘。

不要和 Phone View、CarPlay Full、Android Auto+ 同时打开，它们占用车机的同一部分。

## 使用

### CarPlay

打开 CarPlay+，等它进入全屏后**再连接 iPhone**，CarPlay 会自动全屏打开。按车机的 Home 键退出，回到应用后点 **CarPlay** 继续。

如果 iPhone 在应用启动前已经连接，画面只有原厂尺寸：保持 CarPlay+ 全屏打开，拔插一次 iPhone 即可。

车辆启动后，车机会自动打开锁车前最后使用的应用，大约需要一分钟，也可能不执行。想让 CarPlay+ 自动启动，锁车前请让它留在屏幕上；启动后等它出现再连接 iPhone。

### Android Auto

1. 在车辆设置中关闭原厂 Android Auto 的自动启动。
2. 点首页的 **Android Auto** 卡片开启（下次启动会记住）。
3. 用数据线把手机接到原厂 Android Auto 使用的接口，解锁手机，首次连接按提示允许。

### 车况

点续航卡片进入。应用不知道您的车“全部关闭”时发出什么信号，所以请先关好所有车门车窗、检查胎压，再点**设为全关基准**。它不能代替原厂警告。

### 天气和油价

点天气标签，选一次所在城市。如果车机提供定位，之后天气跟随车辆。发送给 Open-Meteo 的只有四舍五入到约 10 公里的位置，以及搜索时输入的城市名。首页和车况页的“当地气温”来自天气数据，不是车上的温度传感器。

油价是所选城市所在省份的最高零售限价，取自东方财富数据中心，打开主页时自动更新；没选城市时显示江苏省的价格。换城市后油价随之切换，但不跟随车辆位置。联网失败时显示该省上次保存的价格，江苏省还内置了 2026-12-25 的价格。98 号汽油没有限价，不显示；部分省份没有 89 号。四川、广东等省内部分价区，个别城市会与显示的价格略有出入。港澳台和国外没有油价数据。

这个接口是网页公开接口，不是正式对外服务，将来可能变化。请求中不包含车辆信息或位置。实际价格以加油站标价为准。

### 换成自己车的照片

准备一张无背景的车头正面照（640 × 450 或同比例，且您有权使用）：

```sh
pip install numpy pillow
mkdir -p Lysview
python art/car.py my-car.png Lysview
```

把生成的 `Lysview` 文件夹放到 U 盘，在应用打开且 CarPlay 未显示时插入车机。

## 已知限制

* 尚未在真车上长时间验证性能、内存占用和稳定性。
* 运行 CarPlay+ 时请只在应用内使用 CarPlay，原厂 CarPlay 界面可能黑屏或绿屏，拔插一次 iPhone 可恢复。不要同时打开 Android Auto+ 等占用同一部分的应用。
* 倒车影像出现后，应用不会自动回到全屏，需要手动点回。有原版用户反馈，倒车时按 Home 键会让车机死机重启，2.3.2 为此做了改动，但还没有实车验证；建议影像消失几秒后再按 Home 键。
* 全屏尺寸只改在车机内存里，不修改车辆任何文件或设置，不启动本应用重启车机即恢复原样。
* 请安全驾驶，并遵守当地法律。

## 开发

* 界面在 `qml/`，原生代码在 `view/`，打包脚本是 `build.py`。
* 在 Linux 电脑上运行 `bash preview.sh` 可预览界面，天气和油价会真实联网。所需软件包和快捷键见脚本开头；CarPlay 和车辆数据不在预览范围内。
* `art/simulator.html` 是界面设计模拟器，用浏览器打开即可（需联网加载 three.js）。
* 车机画不了实时 3D，车模是预先渲染的图片（`qml/car3d/`）。修改模型后运行 `python art/stage3d.py` 重新渲染。
* 发布更新时，`app.conf` 里的 `Version` 必须比当前高，车机才会提示升级。

原版的实现原理见[原项目说明](https://github.com/Zephyre195/lysviewv2.0#how-it-works)。

## 许可

* 本应用按 [GPL 2.0](LICENSE) 发布，见 [NOTICE.txt](NOTICE.txt)。
* `ihu30/` 为 GPL 2.0，其中 `ihu30/h264/` 为 LGPL 2.1 或更高版本，见 [ihu30/NOTICE.txt](ihu30/NOTICE.txt)。
* `auto/`（Android Auto）是独立程序，按 [GPL 3.0](auto/LICENSE) 发布，包含 [BearSSL](auto/third_party/bearssl/LICENSE.txt)（MIT）和 FFmpeg 的 H.264 解码器（[LGPL 2.1 或更高版本](auto/third_party/ffmpeg/COPYING.LGPLv2.1)），见 [auto/THIRD-PARTY.md](auto/THIRD-PARTY.md)。
* `ihu/` 中的打包工具来自 aaayd 的 [SPAppstore](https://github.com/aaayd/SPAppstore)，按 [PolyForm Noncommercial 1.0.0](ihu/LICENSE.md) 发布：可非商业使用，不得出售。
* `ihu/openihu/` 来自 OpenIHU SDK（[MIT](ihu/openihu/LICENSE)）。
* `web/stb/`（仅 IHU 3.0 版本使用）为公有领域代码。安装包内的证书列表来自 Mozilla（[MPL 2.0](https://mozilla.org/MPL/2.0/)）。

## 致谢

* **Zephyre195**：[Lysview](https://github.com/Zephyre195/lysviewv2.0) 原作者。如果想捐助原作者，请到原项目页面。
* **aaayd**（[SPAppstore](https://github.com/aaayd/SPAppstore)、SensusAuto、SensusMirror），以及 [Android Auto+](https://github.com/aaayd/SPAppstore-Repo) 的所有参与者，其中包括 **Joker** 和 **AYastrebov**
* **nis057489**（[CarPlay Core](https://github.com/nis057489/Sensus-CarPlay-Core)）：每秒 60 帧的画面绘制
* **kaamo5**（[IHU 3.0 版本](https://github.com/kaamo5/lysviewv2.0)），以及其中的 **mazzarin**、**Salru13**、**KxP**
* **mrmees**（[OpenAuto Prodigy](https://github.com/mrmees/openauto-prodigy)、[open-android-auto](https://github.com/mrmees/open-android-auto)）和 **opencardev**（[aasdk](https://github.com/opencardev/aasdk)）
* **Thomas Pornin**（[BearSSL](https://bearssl.org)）和 [FFmpeg](https://ffmpeg.org) 开发者
* [OpenIHU](https://github.com/x119/OpenIHU)
* [Open-Meteo](https://open-meteo.com)：天气数据服务（CC BY 4.0）
* **Saki**（[sensus-capture](https://github.com/sls13n/sensus-capture)）
* **madboydwg**（[vbf-usb-pack](https://github.com/madboydwg/vbf-usb-pack)）
* **Sean Barrett** 等（[stb_image](https://github.com/nothings/stb)）

本项目是独立项目，与以上各方以及 Volvo Cars、Apple、Google 无隶属或背书关系。“Android Auto”是 Google 的商标，“CarPlay”是 Apple 的商标。
