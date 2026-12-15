<p align="center">
  <img src="Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="120" alt="足扑图标">
</p>

# 足扑 (Zupu)

原生 SwiftUI 虎扑足球客户端（核心版），iOS 18.4+，无第三方依赖。
只看足球：国际足球与中国足球专区。

更新与反馈：[Telegram 频道「叶子🍃」](https://t.me/shuyezit)

功能：足球专区列表（常用专区收藏置顶）、专区帖子流（下拉刷新 / 上拉翻页）、
帖子详情图文、亮评、全部回复翻页、深浅模式、正文字号。

## 设计原则：只看不发

足扑只做阅读：不登录、不发帖、不回复、不点亮、不收藏帖子。
所有内容匿名读取，不产生任何写操作。

## 数据来源

数据来自虎扑移动版公开页面与接口（m.hupu.com 专区 / 帖子流 / 帖子详情，
回复翻页走 bbs.hupu.com 桌面版页面），均为匿名可访问的公开数据。
本项目与虎扑官方无任何关联，图标为自绘，未使用官方 logo。
内容版权归原作者与虎扑所有。

## 安装

SideStore / AltStore 添加源：

```
https://raw.githubusercontent.com/ggjff/zupu/main/apps.json
```

Release 里是未签名 IPA，需自签安装。最低 iOS 18.4。

## 构建

XcodeGen 生成工程后用 Xcode 构建；CI 见 `.github/workflows/build.yml`
（macos-15 / macos-15-intel 双池并行，版本号 0.1.\<run_number\>）。

## 许可证

GPL-3.0，见 [LICENSE](LICENSE)。
<!-- rebuild 2026-12-16 01:15 CST -->
