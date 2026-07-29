<div align="center">
  <img src="assets/branding/app_icon.png" width="104" alt="曜迹应用图标 / YAOJI app icon">
  <h1>曜迹</h1>
  <p><strong>日月轨迹与天文历</strong></p>
  <p><strong>YAOJI — Sun &amp; Moon Planner</strong></p>
  <p>提前知道太阳何时升落，又会从哪里升起、向哪里落下。</p>
  <p>Know when and where the Sun will rise and set.</p>
  <p>
    <img src="https://img.shields.io/badge/version-7.0.2%2B65-4FC3F7" alt="版本 / Version 7.0.2+65">
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Desktop-263238" alt="Android、iOS 和桌面平台 / Android, iOS and desktop">
    <img src="https://img.shields.io/badge/network-fully_offline-2E7D32" alt="完全离线 / Fully offline">
  </p>
  <p>
    <a href="../../releases/latest"><strong>下载最新版本 · Download the latest release</strong></a>
  </p>
  <p>
    <a href="#中文使用说明">中文</a>
    ·
    <a href="#english-user-guide">English</a>
    ·
    <a href="#技术说明--technical-notes">技术说明 / Technical Notes</a>
  </p>
</div>

![曜迹今日页面：日月高度、晨昏环、方位与时间推演 / Today view with altitude, twilight, azimuth and time simulation](screenshot/page1.png)

---

<a id="中文使用说明"></a>

## 中文使用说明

曜迹的出发点很简单：**为了更好地观赏一次日出或日落**。它可以在出发前确认
日出、日落和晨昏的时间与方向；月相、历法、节气、三维地球和日月食则是围绕
同一条时间轴提供的延伸功能。

### 下载

从 [GitHub Releases](../../releases/latest) 下载对应平台的成品，并按该版本的
说明安装。普通用户不需要 Flutter 或源代码。

### 怎么用

1. **选择地点和日期**：使用 GPS、离线地点库或手动坐标，然后选择“现在”
   或“推演”。
2. **看今日表盘**：日出、日落、晨昏时刻、方向和日月位置都在表盘上，
   不需要通过高度曲线判断。晨昏分段的配色大致对应天空颜色，但实际景象会
   受天气影响。
3. **用 AR 对准天际线**：在 Android/iOS 真机上，把镜头对准海岸线、丛林
   或山脊的天际线，再让中心准星对准日月轨迹，界面会显示轨迹经过该位置的
   预计时间。

> **观测建议：**提前到场等待。如果表盘显示已经日出、视野又无遮挡，但仍然
> 看不到太阳，通常说明天气或能见度太差，可以考虑提前离开；有山体或树林遮挡
> 时，以 AR 轨迹与天际线交点的预计时间为参考。

### 其他功能

天象页提供日月高度、月相和二十四节气；日历页汇集公历、农历和多种纪年；
地球页用于三维观察日月运动、检索日月食并查看食带和全球可见范围。

### 平台与隐私

支持 Android、iOS、Windows、macOS 10.15 及以上和 Linux；AR 仅在移动端真机
启用。应用完全离线，无账号、遥测或云端服务，不上传地点；定位与摄像头仅在
对应功能需要时使用，AR 页面进入后台后会释放摄像头。

---

<a id="english-user-guide"></a>

## English User Guide

YAOJI began with one simple goal: **to make sunrise and sunset easier to
understand, plan and enjoy**. It shows their time and direction before you head
out; Moon phases, calendars, solar terms, the 3D Earth and eclipses are
extensions of the same timeline.

### Download

Get a packaged build for your platform from
[GitHub Releases](../../releases/latest) and follow that release's notes.
Regular users do not need Flutter or the source code.

### How to use it

1. **Choose a place and date** with GPS, the offline place database or manual
   coordinates, then use Now or Simulation mode.
2. **Read the Today dial** for sunrise, sunset, twilight, direction and
   Sun/Moon position. There is no need to infer these events from the altitude
   chart. Twilight colours roughly follow the expected sky colours, although
   weather can change the actual view.
3. **Aim AR at the skyline** on a physical Android or iOS device. Point the
   camera at a coastline, treeline or mountain ridge, then place the centre
   reticle on the Sun/Moon path to see the predicted time at that position.

> **Practical tip:** Arrive early. If the dial says sunrise has passed and the
> horizon is unobstructed but the Sun is still invisible, weather or visibility
> is probably too poor and you may choose to leave early. Where hills or trees
> block the horizon, use the predicted AR path–skyline intersection time.

### Other features

Sky covers Sun/Moon altitude, Moon phases and solar terms. Calendar combines
Gregorian, Chinese lunar and other calendar systems. Earth provides a 3D view
of Sun/Moon motion, eclipse search, eclipse paths and global visibility.

### Platforms and privacy

YAOJI supports Android, iOS, Windows, macOS 10.15 or later, and Linux. AR is
available only on physical mobile devices. The app is fully offline, requires
no account, telemetry or cloud service, and does not upload location data.
Location and camera access are used only when their features need them; the AR
camera is released when the page enters the background.

---

## 界面预览 · Screenshots

| 今日：实时昼夜分界 / Today | 天象：高度、月相与节气 / Sky |
| --- | --- |
| ![今日页面的实时昼夜分界 / Real-time daylight boundary](screenshot/page1.1.png) | ![日月高度、月相与节气 / Altitude, Moon phase and solar terms](screenshot/Page2.png) |

| 多历法月历 / Calendar | 多语言与主题 / Languages and themes |
| --- | --- |
| ![多历法月历 / Multi-calendar month view](screenshot/page3.png) | ![语言和主题设置 / Language and theme settings](screenshot/page6.png) |

| 三维地球与交食 / 3D Earth and eclipses | 全球可见范围 / Global visibility |
| --- | --- |
| ![三维地球上的交食轨迹 / Eclipse paths on the 3D Earth](screenshot/page4.png) | ![二维地图上的日食可见范围 / Global solar-eclipse visibility](screenshot/page5.png) |

<div align="center">
  <img src="screenshot/ar.jpg" width="320" alt="隐藏相机画面后的移动端 AR 界面 / Mobile AR with the camera image hidden">
  <br>
  <sub>移动端 AR / Mobile AR — 受拍摄天气与隐私限制，示例隐藏相机画面，仅展示轨迹和 HUD 叠加层。The camera image is hidden because of weather and privacy; only the path and HUD overlays are shown.</sub>
</div>

---

<a id="技术说明--technical-notes"></a>

## 技术说明 · Technical Notes

以下内容面向希望从源码运行、构建或研究历算实现的开发者。普通用户请直接从
[GitHub Releases](../../releases/latest) 下载成品。

The following sections are for developers who want to run, build or inspect
the implementation. Regular users should download a packaged build from
[GitHub Releases](../../releases/latest).

### 开发环境 · Development environment

- Flutter stable；当前项目使用 Flutter `3.44.6`
- Flutter stable; the current project uses Flutter `3.44.6`
- Dart SDK `^3.12.2`
- 对应目标平台的官方构建工具链 / Official toolchain for the target platform

```bash
flutter pub get
flutter run
```

使用 `flutter devices` 查看运行目标，再通过 `flutter run -d <device-id>`
指定设备。

Use `flutter devices` to list targets, then select one with
`flutter run -d <device-id>`.

静态检查 / Analysis:

```bash
flutter analyze
```

原生平台分别需要 Android SDK、Xcode、Visual Studio C++ 桌面开发工具或
Linux 桌面构建依赖。Release 使用的签名与维护脚本不包含在公开仓库中。

Native builds require the Android SDK, Xcode, Visual Studio C++ desktop tools,
or the relevant Linux desktop dependencies. Release signing and maintainer
tooling are not included in the public repository.

### 历算与渲染 · Calculation and rendering

[`lib/core/calendar_engine.dart`](lib/core/calendar_engine.dart) 是界面与历算
核心之间的统一入口，负责儒略日、跨公元纪年、定气定朔、农历排月、节日、
太阳/地球 VSOP87、月球 ELP 级数、日月升中降、晨昏、地平坐标、干支与
历法换算。

[`lib/core/calendar_engine.dart`](lib/core/calendar_engine.dart) is the
single entry point between the interface and calculation core. It covers
Julian dates, astronomical year numbering, solar terms, new moons, the Chinese
lunar calendar, VSOP87 solar/Earth calculations, ELP lunar series, rise,
transit and set events, twilight, horizontal coordinates, Gan-Zhi and calendar
conversion.

[`lib/core/eclipse_engine.dart`](lib/core/eclipse_engine.dart) 在同一套星历坐标
上完成日月食搜索和几何求解，包括章动、ΔT、地形视差、地球椭球、
半影/本影/伪本影、贝塞尔要素、接触时刻和地表投影。食带与中心轨迹均实时
计算，不使用预制食带纹理。

[`lib/core/eclipse_engine.dart`](lib/core/eclipse_engine.dart) performs
eclipse search and geometry in the same ephemeris frame, including nutation,
ΔT, topocentric parallax, the Earth ellipsoid, penumbra/umbra/antumbra,
Besselian elements, contacts and surface projection. Eclipse limits and centre
lines are calculated rather than loaded from pre-rendered textures.

仓库内的 [`packages/sxwnl_spa_dart/`](packages/sxwnl_spa_dart/) 提供纯 Dart
历算实现；三维地球由 `three_js` 驱动，并通过 ANGLE 渲染。

The in-repository
[`packages/sxwnl_spa_dart/`](packages/sxwnl_spa_dart/) package provides the
pure-Dart calculation core. The 3D Earth is driven by `three_js` and rendered
through ANGLE.

### 年份范围与精度 · Date range and accuracy

曜迹允许查询天文年 `-4712` 至 `9999`。天文纪年包含 0 年：
`0 = 公元前 1 年`，`-1 = 公元前 2 年`。

YAOJI accepts astronomical years from `-4712` to `9999`. Astronomical year
numbering includes year zero: `0 = 1 BCE`, `-1 = 2 BCE`.

“算法可计算”不表示所有年代都具有现代观测精度。主要不确定性来自地球自转
`ΔT` 的历史重建和远期外推。

“Computable” does not mean that every date has modern observational accuracy.
The main uncertainty is the historical reconstruction and long-term
extrapolation of Earth-rotation `ΔT`.

| 年份 / Years | 等级 / Range | 保守提示 / Conservative timing guidance |
| --- | --- | --- |
| 1600—2050 | 观测约束 / Observation-constrained | 通常小于 1 分钟 / Usually under 1 minute |
| -1000—3000 | 高可信模型 / High-confidence model | 约 ±5 分钟 / About ±5 minutes |
| -2000—5000 | 扩展验证 / Extended validation | 约 ±30 分钟 / About ±30 minutes |
| 其余 / Outside these ranges | 长期外推 / Long-term extrapolation | 可能数小时或更大 / Possibly hours or more |

以上是保守的界面提示，不是精度担保。长期结果适合周期观察，不应用于法律定日、
安全导航或要求严格误差界限的专业工作。

These are conservative interface warnings, not accuracy guarantees. Long-term
results are useful for observing broad cycles, not legal dating, safety
navigation or professional work requiring strict error bounds.

### 项目结构 · Repository layout

```text
calendar/
├─ lib/
│  ├─ core/               # 历算与应用服务 / engines and app services
│  ├─ screens/            # 页面 / application screens
│  ├─ ui/                 # 主题与绘制 / themes and painters
│  └─ l10n/               # 九种语言 / nine interface languages
├─ packages/
│  └─ sxwnl_spa_dart/     # 纯 Dart 历算包 / pure-Dart calculation package
├─ assets/                # 离线数据与纹理 / offline data and textures
├─ android/ ios/          # 移动端工程 / mobile projects
├─ windows/ macos/ linux/ # 桌面工程 / desktop projects
└─ screenshot/            # README 截图 / README screenshots
```

`.dart_tool/`、`build/`、`dist/`、签名密钥、测试、维护/发布脚本、日志和
其他非运行必需内容由 `.gitignore` 排除。

Generated and maintainer-only content—including `.dart_tool/`, `build/`,
`dist/`, signing keys, tests, release scripts and logs—is excluded by
`.gitignore`.

### 来源与致谢 · Sources and acknowledgements

- 天文与农历算法 / Astronomy and Chinese calendar:
  许剑伟《寿星天文历》 / Xu Jianwei, SXWNL.
- 纯 Dart 移植 / Pure-Dart port:
  [`sxwnl_spa_dart`](packages/sxwnl_spa_dart/)（MIT）。
- 三维渲染 / 3D rendering: `three_js`, `three_js_line`（MIT）。
- 国界 / Country boundaries:
  [Natural Earth](assets/maps/README.md)（公共领域 / Public domain, CC0）。
- 离线地点 / Offline places:
  [GeoNames](assets/geography/README.md)（CC BY 4.0）。
- 地球纹理 / Earth textures:
  [Solar System Scope and NASA](assets/earth/README.md)。
- 月球影像 / Moon imagery:
  [NASA SVS / LRO](assets/moon/README.md)。
- 设备航向 / Device heading: `flutter_device_compass`（MIT）。

使用或再实现时请保留原作者署名。商业使用前，请自行确认底层算法、代码、
数据和素材的许可与署名要求。

Please retain attribution to the original authors. Before commercial use,
verify the licensing and attribution requirements of the algorithms, code,
data and media.

### 许可证 · License

本仓库目前没有在根目录声明统一的开源许可证。除第三方组件、数据和素材明确
标注的许可外，仓库公开可见不代表授予复制、修改或再分发权限。

This repository currently has no single root-level open-source licence. Unless
a third-party component, dataset or asset states otherwise, public visibility
does not grant permission to copy, modify or redistribute the repository.

`packages/sxwnl_spa_dart/` 中的代码按其目录内的
[`LICENSE`](packages/sxwnl_spa_dart/LICENSE) 采用 MIT 许可证发布。

Code under `packages/sxwnl_spa_dart/` is released under the MIT License in its
own [`LICENSE`](packages/sxwnl_spa_dart/LICENSE).

> **免责声明 · Disclaimer**
>
> 本项目提供的历法、天象、交食和 AR 结果仅供学习、研究与观测规划参考，
> 不构成导航、测量、法律或其他专业意见。使用者应自行验证关键结果。
>
> Calendar, sky, eclipse and AR results are provided for learning, research and
> observation planning only. They are not navigation, surveying, legal or
> other professional advice. Verify all critical results independently.
