# iOS 直播间实时字幕 设计

范围: 仅 iOS。其他平台不实现,入口不显示。

## 目标
- 任意直播间可手动开启实时字幕,识别当前播放的音频,字幕随画面滚动。
- 识别在端侧完成,音频不上传。
- 可选翻译,默认后端为 Index-Translate 在线 API,只上传字幕文本。
- 字幕样式复用视频 CC 字幕设置(字号、背景不透明度、描边、字重、边距)。

## 非目标
- 官方字幕轨逆向。
- 非 iOS 平台。
- 视频 CC 字幕或 mpv 字幕渲染的改动。
- 保存字幕历史、导出。

## 架构
Flutter 层通过 MethodChannel 控制,通过 EventChannel 接收字幕事件。

1. 音频采集(Swift, `LiveCaptionPlugin`)
   - `RPScreenRecorder.shared().startCapture`,仅取 `.audioApp` 样本,忽略视频与麦克风。
   - 用户每次开启时会看到系统授权弹窗。拒绝则回报错误,开关回到关闭。
   - 退出直播间、关闭开关、播放器暂停超时时调用 `stopCapture`。
2. 识别(Swift)
   - iOS 26+: `SpeechAnalyzer` + `SpeechTranscriber`(volatile 与 final 结果)。
   - iOS 26 以下: `SFSpeechRecognizer`,`requiresOnDeviceRecognition = true`,按段重启。
   - 不支持端侧识别的语言则提示不可用,不回落到联网识别。
   - 识别语言: 默认中文(zh-CN),设置中可选。
3. 事件格式
   - `{id, text, isFinal, ts}`。草稿 (`isFinal=false`) 持续覆盖同一 `id`,定稿后固定。
4. 翻译(Dart, `LiveCaptionTranslator` 接口)
   - `IndexTranslateTranslator`(默认): OpenAI 兼容 `https://index-translate.bilibili.com/v1`,35B-A3B,只翻译定稿句。串行队列,超时 8 秒,失败只显示原文。
   - `AppleTranslationTranslator`(可选,后续): 通过 `Translation` 框架。本期只预留接口,不实现。
   - 翻译开关默认关闭。仅个人使用,不弹隐私或合规提示。
5. 渲染(Dart)
   - 直播页新增字幕层,位于画面上、弹幕下。使用 `PlPlayerController` 的 CC 字幕样式字段生成 `TextStyle`。
   - 显示最近 2 条;模式: 原文 / 译文 / 双语。草稿用于原文,翻译只跟随定稿句。

## 设置
- 直播间实时字幕(默认关,仅 iOS 显示)。
- 识别语言、翻译开关、目标语言、显示模式。
- 样式沿用已有 CC 字幕设置页,不新增样式项。

## 关键风险与验证
- ReplayKit `.audioApp` 在画中画与后台下是否持续出样本: 真机实测,结论写进 README 注释。
- `.audioApp` 是否包含 media_kit(audiounit) 的输出: 真机实测,这是方案成立的前提。若没有样本,停止并回到路线讨论。
- iOS 部署目标为 14.0,新 API 必须用 `#available` 守卫。
- 公共翻译 API 无公开限流承诺,所以翻译串行并节流。
- 模拟器无法验证 ReplayKit 音频与 Speech,需要真机验收。

## 测试
- Dart: 字幕事件合并(草稿覆盖、定稿固定)、翻译队列(串行、超时、失败回退)、显示模式。
- Swift: 无 Xcode 单测基础,不新增。以真机验收为准。
