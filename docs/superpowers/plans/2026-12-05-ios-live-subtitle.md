# iOS 直播间实时字幕 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 iOS 直播间用系统 Speech 对当前播放音频做端侧实时识别,可选用 Index-Translate 翻译,以 CC 字幕样式显示。

**Architecture:** Swift 插件 `LiveCaptionPlugin` 用 ReplayKit 抓 `.audioApp`,送入 Speech,通过 EventChannel 下发 `{id,text,isFinal,ts}`。Dart 侧 `LiveCaptionController` 合并事件、驱动翻译,`LiveCaptionOverlay` 渲染。

**Tech Stack:** Flutter/GetX, Swift (ReplayKit, Speech `SpeechAnalyzer`/`SFSpeechRecognizer`), Dio/现有网络层, Hive `Pref`。

**Spec:** `docs/superpowers/specs/2026-12-05-ios-live-subtitle-design.md`

## Global Constraints

- 仅 iOS;其他平台不显示入口,不编译调用。
- iOS 部署目标 14.0;iOS 26 的 `SpeechAnalyzer` 必须 `#available(iOS 26.0, *)` 守卫,旧系统用 `SFSpeechRecognizer` 且 `requiresOnDeviceRecognition = true`。
- 不支持端侧识别时提示不可用,不回落联网识别。
- 音频不上传;翻译只发送定稿句文本。
- 翻译端点 `https://index-translate.bilibili.com/v1`(OpenAI 兼容),模型 35B-A3B,串行,超时 8 秒,失败只显示原文。
- 翻译开关默认关,个人使用,不加隐私/合规提示。
- 字幕样式复用 `PlPlayerController` 的 `subtitle*` 字段,不新增样式项。
- 字幕层在画面上、弹幕下。

## Review Focus

- 用户拒绝 ReplayKit 授权: 开关回到关闭,不崩溃。
- 直播暂停、切后台、退出直播间: 停止采集并释放识别器,重进可重新开启。
- 识别长时间静音: 字幕在 3 秒后淡出,不残留旧句。
- 翻译响应乱序或超时: 译文不得挂到别的句子上。
- 空文本或纯标点的识别结果: 不产生空字幕行。

---

### Task 1: 音频采集原型(真机门槛)

**Files:**
- Create: `ios/Runner/LiveCaptionPlugin.swift`
- Modify: `ios/Runner/AppDelegate.swift`(注册插件)
- Create: `lib/pages/live_room/caption/live_caption_bridge.dart`

**Interfaces:**
- Produces: MethodChannel `com.example.piliplus/live_caption` 方法 `start()` / `stop()`;EventChannel `com.example.piliplus/live_caption/events`。本任务事件为 `{"type":"level","rms":double}`。Dart: `LiveCaptionBridge.start() -> Future<void>`(拒绝授权抛 `PlatformException(code:'denied')`)、`stop()`、`Stream<Map> events`。

- [ ] **Step 1:** 在 `LiveCaptionPlugin.swift` 实现 `FlutterPlugin`:`start` 调 `RPScreenRecorder.shared().startCapture`,只处理 `.audioApp`,每个缓冲计算 RMS 并通过事件流发出;`stop` 调 `stopCapture`。授权失败返回 `FlutterError(code:"denied")`。
- [ ] **Step 2:** 在 `AppDelegate.swift` 按 `PipPlugin` 的写法注册。
- [ ] **Step 3:** 写 `LiveCaptionBridge`,仅在 `Platform.isIOS` 时可用。
- [ ] **Step 4:** 临时在直播页 `lib/pages/live_room/view.dart` 加一个调试按钮,开启后在屏幕上显示 RMS(不提交)。
- [ ] **Step 5(真机门槛):** 真机进入直播间,开启后 RMS 在有声音时明显大于 0,静音时接近 0;再测切画中画、锁屏。**若直播音频无样本,停止并回到路线讨论。**
- [ ] **Step 6:** 移除调试按钮,提交 `feat(ios): live caption audio capture plugin`。

### Task 2: 识别与字幕状态

**Files:**
- Modify: `ios/Runner/LiveCaptionPlugin.swift`
- Create: `lib/pages/live_room/caption/caption_event.dart`, `lib/pages/live_room/caption/live_caption_state.dart`
- Test: `test/pages/live_caption_state_test.dart`

**Interfaces:**
- Consumes: Task 1 的 Bridge 与通道。`start({String locale})` 增加语言参数,默认 `zh-CN`。
- Produces: 事件 `{"type":"caption","id":int,"text":String,"isFinal":bool,"ts":int}`;`class CaptionEvent`(同字段,`CaptionEvent.fromMap`);`class LiveCaptionState`:`void apply(CaptionEvent)`、`List<CaptionLine> get lines`(最多 2 条,最新在后)、`void expire(int nowMs)`;`class CaptionLine { int id; String text; bool isFinal; String? translation; }`。

- [ ] **Step 1: 写失败测试** `live_caption_state_test.dart`,断言:同 `id` 的草稿覆盖旧文本;`isFinal=true` 后同 id 的后续草稿被忽略;只保留最近 2 条;空白或纯标点文本被丢弃(Review Focus);`expire(ts+3000)` 后清空(Review Focus)。
- [ ] **Step 2:** `flutter test test/pages/live_caption_state_test.dart` 应失败(类未定义)。测试运行需用补丁版 Flutter SDK 的临时副本,见记忆笔记。
- [ ] **Step 3:** 实现 `CaptionEvent`、`LiveCaptionState`。
- [ ] **Step 4:** 测试通过。
- [ ] **Step 5:** Swift: 抽出 `CaptionRecognizer` 协议,两个实现 `SpeechAnalyzerRecognizer`(iOS 26+)与 `LegacyRecognizer`。后者每约 50 秒或收到 final 后重启请求。端侧不可用时 `start` 返回 `FlutterError(code:"unsupported")`。
- [ ] **Step 6(真机):** 中文直播中字幕事件持续到达,草稿逐步更新、停顿后定稿。
- [ ] **Step 7:** 提交 `feat(ios): on-device live caption recognition`。

### Task 3: 翻译后端

**Files:**
- Create: `lib/pages/live_room/caption/caption_translator.dart`, `lib/pages/live_room/caption/index_translate_translator.dart`
- Test: `test/pages/caption_translator_test.dart`

**Interfaces:**
- Produces: `abstract class CaptionTranslator { Future<String?> translate(String text, {required String target}); }`;`class IndexTranslateTranslator implements CaptionTranslator`(构造参数 `Future<String> Function(String text, String target) request`,默认实现调用 OpenAI 兼容 chat completions,超时 8 秒);`class CaptionTranslationQueue`:`CaptionTranslationQueue(CaptionTranslator, {required String target})`、`void enqueue(int id, String text)`、`Stream<({int id, String text})> results`。

- [ ] **Step 1: 写失败测试**:用假 translator 断言队列串行执行(并发数 1);超时或抛错时不产出 result 且队列继续处理下一条;乱序完成时 result 带正确 `id`(Review Focus);重复 `id` 不重复翻译。
- [ ] **Step 2:** 运行测试,应失败。
- [ ] **Step 3:** 实现队列与 `IndexTranslateTranslator`。提示词: 系统消息说明"直播字幕,简短,只输出译文"。
- [ ] **Step 4:** 测试通过。
- [ ] **Step 5:** 提交 `feat: caption translation queue with Index-Translate`。

### Task 4: 渲染与直播页集成

**Files:**
- Create: `lib/pages/live_room/caption/live_caption_controller.dart`, `lib/pages/live_room/caption/live_caption_overlay.dart`
- Modify: `lib/pages/live_room/view.dart`(在播放层 Stack 中、弹幕下插入 overlay), `lib/pages/live_room/controller.dart`(持有并释放 controller)
- Test: `test/pages/live_caption_overlay_test.dart`

**Interfaces:**
- Consumes: Task 2 `LiveCaptionState`/Bridge,Task 3 `CaptionTranslationQueue`。
- Produces: `class LiveCaptionController extends GetxController`:`RxBool enabled`、`Future<void> toggle()`、`dispose` 时调用 `bridge.stop()`;`enum CaptionDisplayMode { original, translated, bilingual }`;`LiveCaptionOverlay(controller, textStyle, strokeStyle...)` 使用 `PlPlayerController.getSubConfig` 的样式。

- [ ] **Step 1: 写失败 widget 测试**:三种显示模式下渲染的文本正确;译文未到时双语模式只显示原文;`enabled=false` 时不渲染。
- [ ] **Step 2:** 运行,应失败。
- [ ] **Step 3:** 实现 overlay 与 controller;控制器在定稿句触发翻译,结果按 `id` 写回 `CaptionLine.translation`。授权被拒或 `unsupported` 时 `enabled` 回到 false 并 toast。
- [ ] **Step 4:** 在直播页底部控制栏(`widgets/bottom_control.dart`)加字幕开关按钮,仅 iOS 显示;退出直播间、暂停超时、切后台调用 `stop`。
- [ ] **Step 5:** 测试通过后真机验收:字幕随画面滚动,样式随 CC 设置变化,静音 3 秒淡出。
- [ ] **Step 6:** 提交 `feat(ios): live room caption overlay`。

### Task 5: 设置项

**Files:**
- Modify: `lib/utils/storage_key.dart`, `lib/utils/storage_pref.dart`, `lib/pages/setting/models/play_settings.dart`

**Interfaces:**
- Produces: `SettingBoxKey.liveCaptionLocale`(默认 `zh-CN`)、`liveCaptionTranslate`(默认 false)、`liveCaptionTarget`(默认 `en`)、`liveCaptionMode`(默认 `bilingual` 的索引);对应 `Pref` getter。设置项仅 `Platform.isIOS` 时显示。

- [ ] **Step 1:** 添加键与 getter,风格同 `subtitleFontScale`。
- [ ] **Step 2:** 在 `play_settings.dart` 增加四个设置项;`LiveCaptionController` 读取这些值。
- [ ] **Step 3:** `dart analyze --disable-analytics` 无新增问题;真机确认设置生效。
- [ ] **Step 4:** 提交 `feat(ios): live caption settings`。

---

## Self-Review

- 规格覆盖: 采集(T1)、识别含版本回退(T2)、翻译(T3)、渲染与样式复用(T4)、设置(T5)、不弹合规提示(Constraints)。Apple Translation 按规格仅预留接口,即 `CaptionTranslator`。
- 风险门槛: T1 Step 5 为方案成立前提,失败则停止。
- Swift 无单测,按规格以真机验收为准。
