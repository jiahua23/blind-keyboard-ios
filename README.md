# 盲打键盘 iOS

纯单机小游戏：键盘上不显示字母，靠肌肉记忆盲打拼音。

- 26 键全拼 + 9 键九宫格两种模式
- 词库三档：日常高频 / 校园职场 / 长词地狱，shuffle-bag 不重复抽词
- 无尽模式，逐键判定对 / 偏一位 / 按错，结算准度、星级与正确键位图
- 设置页（v1.3，修复开关布局与弹窗重影）：震动强度关/弱/中/强、按键音效、默认键盘与词库、
  拼音提示开关、每局词数（10/20/30/无尽）、历史记录查看与清除，
  设置与成绩都只存本机 localStorage
- 无网络、无账号，成绩记录只存本机

## 构建

GitHub Actions 在 macOS runner 上用 `swiftc` 编译 Swift + WKWebView 壳，
打包成未签名（ad-hoc）IPA，产物在 Actions 的 artifact 里下载。

Bundle ID：`com.tang.blindkeyboard`，最低 iOS 15。

## 安装

下载 `BlindKeyboard-unsigned.ipa` 后，用全能签 / SideStore 等工具
用自己的证书签名安装。
