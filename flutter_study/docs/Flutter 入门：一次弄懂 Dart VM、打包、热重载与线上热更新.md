# Flutter 入门：一次弄懂 Dart VM、打包、热重载与线上热更新

刚接触 Flutter 时，我们很容易产生几个疑问：

- 开发时 Dart 代码是在虚拟机里运行吗？
- 打包成 Android 或 iOS 应用后，Dart 会变成 Java、Kotlin 或 Swift 吗？
- Release 包里还有 Dart VM 吗？
- 开发时能热重载，为什么线上不能直接这样更新？
- iOS 没有普通应用可用的 JIT，Shorebird 又是怎么执行补丁的？

下面以 Android 和 iOS 上的 Flutter 应用为例，先看一行 Dart 代码怎样执行，再看开发、打包和发布后分别发生了什么。

## 一、同一行 Dart 代码可以怎样执行？

假设页面上有一个计数器，每点一次按钮，就把 `count + 1` 的结果存回 `count`，再显示新值。你写的是 Dart 表达式，手机 CPU 执行的是机器指令。这一步加法怎样完成？

**JIT（Just-in-Time，即时编译）**

程序运行期间，JIT 编译器把需要执行的代码编译成机器码。CPU 执行生成的机器码，算出新的计数。生成的代码可以重复使用，下一次点击也可以执行同一段机器码。

**AOT（Ahead-of-Time，提前编译）**

AOT 编译器在构建应用时就生成机器码。用户打开应用时，完成加法所需的机器码已经随安装包交付。JIT 和 AOT 都能生成 CPU 可执行的代码，两者的区别在于**何时编译**。

**解释器**

解释器本身是一个程序。假设交给它的指令表达“取出计数、加一、存回结果”，它就按这些指令完成操作。在这条执行路径上，CPU 运行的是解释器自身的机器码，程序指令是解释器读取的输入。

**Dart VM（Dart 虚拟机）**

Dart VM 为 Dart 程序提供运行环境。除了执行代码，应用还需要运行时（runtime）分配对象、回收内存、执行必要的类型检查。即使加法已经编译好，保存计数的 Dart 对象仍然需要管理。[Dart 原生平台与运行时](https://dart.dev/overview#platform)

## 二、运行 `flutter run` 时发生了什么？

在 Android 或 iOS 上执行 `flutter run`，默认启动 Debug 模式。从源码到按钮响应，一条简化的执行路径如下。[Flutter 构建模式](https://docs.flutter.dev/testing/build-modes)

```text
Dart 源码
  ↓ 开发机上的前端编译器
Kernel 中间表示
  ↓ 设备上的 Dart VM 按需进行 JIT 编译
机器码
  ↓ CPU 执行按钮回调
计数加一
```

**Kernel** 是 Dart 编译工具对程序的一种中间表示。热重载时，开发工具把修改涉及的库增量编译成 Kernel，发送给正在调试的应用。VM 加载更新后的代码，Flutter 再重建 Widget 树。[Flutter 热重载的工作过程](https://docs.flutter.dev/tools/hot-reload#how-it-works)

假设计数保存在页面的 `State` 中，初始值为 0，现在已经点到了 10。分别从这个状态出发，三种操作会得到不同的结果。

| 操作 | 你改了什么 | 手机上会看到什么 |
| --- | --- | --- |
| 热重载（Hot Reload） | 在 `build()` 里把按钮从蓝色改为绿色 | 按钮变绿，计数仍是 10。重建界面时沿用了现有的 `State`。 |
| 热重启（Hot Restart） | 把计数初始值从 0 改为 5 | Dart 应用重新执行 `main()` 并创建新的 `State`，计数显示 5。 |
| 完整重启（Full Restart） | 改了按钮调用的 Kotlin 或 Swift 插件实现 | 停止并重新构建、运行应用后，可以看到原生改动。内存中的计数也会重新初始化。 |

这也解释了一个常见现象。如果只改了 `initState()` 里的初始值，按热重载后，屏幕上通常还是 10。已有 `State` 的 `initState()` 和应用入口 `main()` 都不会因这次重建再次执行。想观察新的初始化逻辑，可以热重启。[Flutter 热重载说明](https://docs.flutter.dev/tools/hot-reload)

## 三、打成安装包后，代码又怎样运行？

同一个计数器准备上架时，构建工具会为目标设备提前准备好 Dart 机器码。可以按三个步骤理解。

1. **编译。** AOT 编译器将 Dart 程序编译成目标 CPU 的机器码，例如 ARM64。这个过程无需先生成 Java、Kotlin 或 Swift 源码。
2. **打包。** 构建工具把编译好的 Dart 代码、Flutter 引擎、Dart 运行时、原生宿主、插件和资源组织成平台产物，并完成相应的签名。项目里的 Kotlin 或 Swift 通常用来编写宿主和插件，例如调用相机。
3. **启动。** 用户打开应用，设备加载已编译的代码。点击按钮时，CPU 执行相应的机器指令，Dart 运行时继续负责内存和对象管理。[Dart 原生平台与运行时](https://dart.dev/overview#platform)

因此，问“Release 里还有没有 Dart VM”，要看具体指哪个部分。**Release 保留运行 AOT 代码所需的 Dart 运行时，开发用的 JIT 编译器则不随普通 Release 包交付。**

| 对比项 | Debug 开发调试 | Release 正式发布 |
| --- | --- | --- |
| Dart 机器码何时准备 | 运行期间按需进行 JIT 编译 | 构建应用时进行 AOT 编译 |
| 谁管理 Dart 对象和垃圾回收 | Dart 运行时 | Dart 运行时 |
| 如何让设备执行改动 | 开发工具连接应用，可热重载或重启 | 用户安装新版本，或由应用预先集成的机制加载适配的更新 |

## 四、应用已经发布，修改怎样到达用户手机？

假设用户手机上装的是商店里的 1.0 版。你在电脑上修好了一段逻辑，手机里仍然是当时发布的程序。能否更新，要看 **1.0 版已经会接收什么**。

| 更新方式 | 手机收到什么 | 一个例子 |
| --- | --- | --- |
| 远程配置 / 服务端驱动 UI | 已安装客户端能识别的数据、规则或布局描述 | 下发 `showBanner: true`，显示客户端已经实现的横幅 |
| WebView + H5 | 新的网页内容和脚本 | WebView 下次加载活动页时展示新版页面，能调用的原生能力取决于已有接口 |
| Dart 补丁（如 Shorebird） | 适配已安装基础版本的程序更新 | 修复 Dart 写的折扣计算，前提是该版本已集成补丁机制 |
| 应用商店新版本 | 新构建的应用 | 增加依赖原生实现的相机插件、升级 Flutter 引擎或更换随包字体 |

开发热重载时，开发工具已经连着正在运行的 Debug 应用。给用户发补丁，则需要识别已安装版本，分发和校验补丁，再由客户端在合适的时机加载。即使用户已经下载了补丁，正在看的页面也可能继续运行旧逻辑，直到下次启动。

## 五、Shorebird 怎样让一次修复生效？

假设购物应用本来应该打九折，但 1.0 版按原价结算。以默认更新策略为例，修复要经过四步。

1. **首次发布。** 团队用 Shorebird 构建 1.0 版，经商店分发给用户。这个基础 Release 已经带有更新器和相应的运行时支持。
2. **修正折扣。** 团队修改 Dart 价格计算逻辑，使 100 元的商品按 90 元结算，并为这个平台的 1.0 基础 Release 构建补丁。
3. **分发补丁。** 应用启动后检查更新，在后台下载与已安装 Release 匹配的补丁。这次打开的应用可以继续使用原来的逻辑。
4. **后续启动加载。** 下载完成后，应用通常在下一次启动时加载补丁。用户再次进入结算页，才会看到修正后的价格。[Shorebird 更新流程](https://docs.shorebird.dev/code-push/system-architecture/)

在 **iOS** 上，能与基础 Release 匹配的代码继续执行原有的 AOT 机器码，需要解释的部分交给随安装包交付的解释器。回到第一节，CPU 可以执行解释器已有的机器码，由解释器按补丁指令算出 90。在 **Android** 上，Shorebird 提供重新编译好的 Dart 代码供运行时加载。两端都依赖基础版本里的更新支持。[Shorebird 平台实现](https://docs.shorebird.dev/code-push/system-architecture/)

这次修复只涉及 Dart 业务逻辑。按 Shorebird 当前支持范围，原生代码、随包资源或 Flutter 版本发生变化时，需要发布新的商店版本。发布补丁也要遵守对应商店的审核要求，Apple 对下载并执行会引入或改变应用功能的代码有专门规定。[Shorebird FAQ](https://docs.shorebird.dev/code-push/faq/) · [Apple 审核规则 2.5.2](https://developer.apple.com/app-store/review/guidelines/#software-requirements)

## 回到开头的五个问题

| 开头的疑问 | 简答 |
| --- | --- |
| 开发时 Dart 代码是在虚拟机里运行吗？ | 是。在移动端 Debug 模式下，Dart VM 提供运行环境，其 JIT 编译器按需生成机器码，交给 CPU 执行。 |
| 打包成 Android 或 iOS 应用后，Dart 会变成 Java、Kotlin 或 Swift 吗？ | 不会。Release 构建直接为目标 CPU 生成 Dart 机器码，再与原生宿主、插件和资源一起打包。 |
| Release 包里还有 Dart VM 吗？ | 保留 Dart VM 的 AOT 运行时，继续管理对象与内存。普通 Release 包不包含开发用的 JIT 编译器。 |
| 开发时能热重载，为什么线上不能直接这样更新？ | 热重载依赖开发工具和运行中的 Debug 应用。发布后更新 Dart 逻辑，需要分发新版本，或使用基础版本中已集成的补丁机制。 |
| iOS 没有普通应用可用的 JIT，Shorebird 又是怎么执行补丁的？ | 在普通商店分发场景中，Shorebird 利用已有 AOT 机器码和预置解释器执行更新后的程序，无需开启调试用的 JIT。 |

## 进阶阅读

### iPhone 真机调试时，热重载为什么不用重新签名？

开发签名让设备能够安装和验证开发包。调试时，设备还要信任开发环境，并按系统要求启用 Developer Mode。开发工具在受授权的调试条件下运行应用，进程可以执行 JIT 在内存中生成的代码。一次热重载更新的是这次运行中的程序，磁盘上的安装包仍保留原来的签名。[Flutter iOS 真机配置](https://docs.flutter.dev/platform-integration/ios/setup)

Apple 的内核源码用 `CS_DEBUGGED` 描述进程曾经或正在被调试且获准运行特定内存页的状态。这个标记说明调试状态与内存执行权限有关。具体执行条件随 iOS 和工具链版本而异，普通 App Store 应用使用正式分发环境的权限。[Apple 进程代码签名标记](https://github.com/apple-oss-distributions/xnu/blob/main/osfmk/kern/cs_blobs.h)

### iOS 补丁怎样调用安装时还不存在的方法？

把刚才的折扣修复展开。基础 Release 中的 `calculatePrice` 原样返回价格，新版把计算交给新增的 `applyDiscount`。

```dart
double calculatePrice(double price) {
  return applyDiscount(price);
}

double applyDiscount(double price) {
  return price * 0.9;
}
```

Shorebird 在构建端把更新程序处理成 iOS 解释器支持的格式。下一次启动加载补丁后，程序可以执行新版调用关系。下面是**教学示意**，用来跟踪一次调用的输入和返回值。图中省略了具体的指令格式、符号解析和调用入口。

```text
结算页请求 calculatePrice(100)
    ↓
按新版逻辑调用 applyDiscount(100)
    ↓
解释器执行补丁里的折扣运算，得到 90
    ↓
结算页使用返回值显示价格
```

即使基础安装包里没有 `applyDiscount` 的机器码，CPU 也可以运行已签名的解释器，由它读取新增方法的指令。对能与基础版本匹配的其他代码，运行时仍可使用原有 AOT 机器码。[Shorebird 系统架构](https://docs.shorebird.dev/code-push/system-architecture/)

### 为什么只改一个函数，也可能影响其他代码的性能？

AOT 编译器可以做**内联**，即把被调用函数的运算直接编进调用者。假如旧版价格公式已被编进结算函数，单独替换价格函数的入口，调用者仍可能执行旧公式。这也是为什么读上面的调用图时，要区分源码中的函数关系与编译后的执行路径。

构建 iOS 补丁时，Shorebird 的链接器会匹配新程序和基础 Release 中可复用的代码。变更及受它影响的部分可能需要解释执行。构建结果里的**链接比例**描述能复用多少代码，用户感受到的速度还取决于这些代码执行得多频繁。一次结算只算一次折扣，与每一帧都执行同一段计算，对耗时的影响会很不同。验证性能时，应在真机上安装基础 Release、加载补丁，再测量实际操作。[Shorebird 补丁性能说明](https://docs.shorebird.dev/code-push/performance/)

## 参考资料

以下为官方资料；Shorebird 能力与平台规则可能变化，具体接入时应核对最新文档。

- [Dart：运行时与编译平台](https://dart.dev/overview#platform)
- [Flutter：Hot reload](https://docs.flutter.dev/tools/hot-reload)
- [Flutter：Build modes](https://docs.flutter.dev/testing/build-modes)
- [Flutter：iOS 开发环境与真机配置](https://docs.flutter.dev/platform-integration/ios/setup)
- [Apple：进程代码签名标记，包括 CS_DEBUGGED](https://github.com/apple-oss-distributions/xnu/blob/main/osfmk/kern/cs_blobs.h)
- [Shorebird：Code Push overview](https://docs.shorebird.dev/code-push/)
- [Shorebird：System Architecture](https://docs.shorebird.dev/code-push/system-architecture/)
- [Shorebird：How Flutter Builds Your App](https://docs.shorebird.dev/flutter-concepts/how-flutter-builds-your-app/)
- [Shorebird：Patch Performance](https://docs.shorebird.dev/code-push/performance/)
- [Shorebird：FAQ](https://docs.shorebird.dev/code-push/faq/)
- [Apple：App Review Guidelines，2.5.2](https://developer.apple.com/app-store/review/guidelines/#software-requirements)
