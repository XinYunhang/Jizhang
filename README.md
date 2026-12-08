# 记账（iOS 26 Liquid Glass 原生版）

基于 iOS 26 原生 SwiftUI + Liquid Glass 液态玻璃框架 + Metal 着色器打造的现代记账与周期订阅管理应用。

## 核心特性
- **概览 3D 票根卡堆 + 标尺时间轴**：动态品牌氛围背景、扇形叠放票根、红针刻度标尺与触感反馈、预算票根进度条、随手记与账单缺口警示。
- **物理 3D 卡片保护膜（防窥撕膜）**：钱包与概览卡片默认贴膜遮挡余额，从右侧拉耳横向或斜向撕开，带卷曲高光与底影，中途松手弹性回贴。
- **水波纹液态玻璃月历 & 年度总览**：Metal 焦散水波玻璃底板，日期格直接呈现品牌图标与日消费额，支持锯齿撕裂票根明细与 12 月年视图。
- **Apple Wallet 叠卡钱包 & 余额推演**：金属光泽叠卡展开、多币种净资产换算、Swift Charts 阶梯式未来 55 天余额推演与透支预警、复古红色「PAID · 已扣」印章流水。
- **报告分析**：月/年切换、环比、近 6 月对比柱状图（含待扣预测斜纹）、分类环形图钻取与商户消费排行。
- **77 个真实官方品牌图标**：内置 AI / 开发 / 视频 / 音乐 / 云存储 / 通讯 / 社交 / 效率 / 学习 / 银行 / 常见商户高清图标，离线零延迟渲染。
- **离线本机助手 + 可选 Gemini API**：不联网即可直接提问账本，也可填写 Gemini API Key 开启深度财务分析。
- **全套设置与隐私保护**：一键隐藏全局金额、深浅色三图预览、分类拖拽排序、iOS 本地扣款通知与 JSON 全量导出/导入。

## GitHub Actions 云端编译无签名 IPA
项目已内置 `.github/workflows/unsigned-ipa.yml`：
1. 推送到 GitHub 仓库的 `main` 分支（或在 Actions 页面手动点击 `Run workflow`）。
2. 自动在 `macos-26` + Xcode 26 + XcodeGen 环境下编译并导出 `Jizhang-unsigned.ipa`。
3. 在 Actions Artifact 下载 `Jizhang-unsigned-ipa`，使用你的个人证书（Feather / ESign / SideStore / AltStore / Sideloadly 等）签名安装到 iPhone。
