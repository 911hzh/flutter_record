# Flutter Socket WebRTC

这个 `README.md` 只用于说明当前 Flutter 项目的开发约定与文档索引。

Socket 功能本身的页面结构、协议、联调方式、前后端对应关系，请查看：

- `SocketFeatureREADME.md`

## 项目定位

当前目录：

- Flutter 前端：`.`

后端联调项目：

- Node 后端：`../flutter_socket_webrtc_server`

## 开发约定

开发过程中需要遵守以下规则：

- 文件名统一使用大驼峰命名。
- 文件夹名统一使用小驼峰命名。
- 结构需要清晰，通常情况下 `page` 目录下面放整个页面以及对应的 `bloc`，一个页面对应一个 `bloc`。
- `lib/base` 目录下面放和业务无关的基础封装类，`store`、`model`、`di` 这类基础能力目录也放在这里。
- `lib/common` 目录下面放可复用的共用基础组件。
- `lib/base/model` 目录下面用于存放数据模型。
- 数据模型统一使用 `json_serializable` 生成代码。
- 依赖注入统一使用 `get_it + injectable`。
- 需要生成依赖注入或模型代码时，统一通过 `build_runner` 执行生成。
- 当前项目中 `injectable_generator` 用于生成依赖注入注册代码。

## 目录说明

### `lib/base`

放和业务无关的基础封装类，例如：

- 底层连接抽象
- 通用连接状态存储
- 全局基础 store
- 全局事件总线与消息转发
- 基础数据模型
- 依赖注入配置
- 与具体业务无关的协议能力

### `lib/common`

放全局可复用的共用基础组件，例如：

- 全局悬浮入口
- 通用展示组件

### `lib/base/model`

放数据模型，例如：

- 连接参数模型
- 认证参数模型
- 通用状态模型
- 协议收发模型

这些模型优先保持为纯数据结构，并通过 `json_serializable` 生成序列化代码。

### `lib/base/store`

放全局基础 store，例如：

- 全局 Socket 管理入口
- 统一连接状态管理
- 订阅分发能力

### `lib/base/msg`

放跨层传递的基础消息模型，例如：

- EventBus 消息体
- Socket 订阅转发消息

### `lib/base/di`

放依赖注入相关文件，例如：

- `injection.dart`
- `injection.config.dart`

### `lib/pages`

放页面级功能模块。通常每个页面目录下会包含：

- 页面 Widget
- 对应页面的 `bloc`
- 页面私有的协议或会话层封装

## 文档拆分说明

当前文档按职责拆成两类：

### 1. 项目约定文档

当前位置：

- `README.md`

负责说明：

- 项目开发约定
- Flutter 目录职责
- 文档索引

### 2. Socket 功能说明文档

位置：

- `SocketFeatureREADME.md`

负责说明：

- Socket 页面结构
- Socket 聊天协议
- 前后端文件职责
- 启动与联调方式

## 备注

如果后续新增新的业务模块，也建议采用同样方式处理：

- 根目录 `README.md` 维护项目级约定
- 根目录使用独立命名的功能说明文档
