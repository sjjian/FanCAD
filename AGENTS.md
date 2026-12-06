# FanCAD

## 项目信息

### 概览

FanCAD 是 AI 原生的专业 2D CAD 桌面应用（Flutter），支持 DWG/DXF 读写、内置 AI 助手、对本机暴露 MCP 服务、以及可由 AI 自行添加插件的插件系统。目标平台 Windows、macOS（发布包仅 Apple Silicon / arm64）、Linux，许可证 GPLv3。设置保存在应用支持目录的 `settings.json`。

命令架构重构的硬约束见 `docs/command-architecture.md`，改 `fancad_command`、`Workspace.invoke` 或命令交互前先读该文件。

### 技术栈

- Dart SDK `^3.10.3`；CI 固定 Flutter 3.38.4（stable）。
- UI：Flutter（Material）、`window_manager`、`screen_retriever`、`super_clipboard`。
- 状态与注入：Riverpod 2.x + `riverpod_annotation`，`build_runner` + `riverpod_generator`。
- 数据模型：Freezed 3 + `json_serializable`。
- 本地化：`flutter_localizations` / ARB，模板 `lib/l10n/app_en.arb`，输出到 `lib/l10n/`（见 `l10n.yaml`）。
- 测试：`flutter_test`（应用与 Flutter 包）、`test`（纯 Dart 包），共享夹具在 `pkg/fancad_test`。
- 包管理：Dart workspace，根 `pubspec.yaml` 的 `workspace:` 列出 `pkg/*`。

### 目录结构

```text
lib/
  main.dart            入口：先加载设置/窗口/构建信息，再 runApp
  fancad.dart          应用层公开导出
  commands/            CAD 命令（CommandDescriptor），按 draw/edit/file/view/query 等分目录
  models/              应用层形状与 JSON（Freezed）
  services/            Riverpod Notifier 与服务
  storage/             settings.json 的 KV 与各业务 view
  screen/              UI（assistant/widgets/settings/workspace/command_line/extension）
  l10n/                ARB 与生成的本地化代码
pkg/
  fancad_core/         CAD 引擎：几何、文档、编辑、DWG/DXF 读写
  fancad_command_v2/   命令约定：InputKind / InputDecl / CommandSpec / CommandRun
  fancad_command_runtime/ 命令运行时：注册表、参数、输入、上下文与 host 端口
  fancad_render/       视口渲染：批处理三角化、空间裁剪、画布控件
  fancad_extension/    插件运行时：每次 run 一个沙箱 JS 引擎，worker isolate
  fancad_ai/           AI 层：provider 抽象、agent loop、上下文构建与变更审批
  fancad_ops/          渐进能力目录：供 AI 与 MCP 使用的 list/help/schema/run
  fancad_widget/       共用控件
  fancad_updater/      桌面自动更新：发布 feed、校验下载、安装计划
  fancad_test/         测试公共设施：表驱动、临时目录、合成图纸
  desktop_open_files/  桌面打开文件事件（Windows/Linux argv、macOS Apple Events）
test/                  与 lib 对应的单元/widget 测试
scripts/               打包与签名脚本（macOS DMG、更新清单）
.github/workflows/     CI 与桌面发布流水线
```

依赖方向：`screen` → `services` → (`models` + storage views) → `SettingsStore` → `pkg/*`；`pkg` 不得 `import package:fancad/...`。

### 生成文件

`*.g.dart`、`*.freezed.dart`、`lib/l10n/app_localizations*.dart` 都是生成物且已入库。改源文件后重新生成，不要手改（详见下方编码规范）。

## 项目规范

### 编码规范

只保留项目特有的实现约束，框架知识不写；需要看具体写法时，参考对应目录的现有实现。

#### 必须

- 改代码前先读同目录的现有实现，优先局部一致，不做无关重构。
- 新代码跟随所在层的目录，Dart 文件用 `snake_case`。
- 依赖只朝下：`screen` → `services` → `models` / storage view → `SettingsStore` → `pkg/*`，且 `pkg` 不得 `import package:fancad/...`。
- 应用层形状只放 `models`，值对象统一 Freezed + `*Model` 后缀、闭合词表用 enum，不手写 `copyWith` / `==`，也不另造平行 DTO，参考 `lib/models/`（图纸用现有 `DocumentSession`）。
- `services` 的状态统一由 `@riverpod` / `@Riverpod` 注解的 Notifier 承载、`state` 即对应 `*Model`，不手写 `Provider()` / `ChangeNotifier`，参考 `lib/services/`（含外观、MCP、助手账户）。
- `storage` 只做 KV 读写、键名和业务 view，`SettingsStore` / `SettingsKeys` 不外泄，只有 composition root 打开 store，参考 `lib/storage/`。
- `screen` 只读 `models` 并通过 `Notifier.select(...)` 订阅切片，不整树 `watch`、不 import `storage`、不做持久化；平移/光标等高频帧只驱动 `Listenable`，参考 `lib/screen/`。
- `services` 不建 Widget，`storage` 不做命令编排；CAD 动词保持 `CommandDescriptor` 放 `lib/commands/`，由 `Workspace.run` / `runHeadless` 调用。
- 能力按是否需要对话分流：不需要的进 CLI/MCP 的 `OperationCatalog`，需要的在 `fancad_ai` 注册 `LlmTool` 且不进 `OperationCatalog`，参考 `pkg/fancad_ops/`、`pkg/fancad_ai/`。
- DWG 导入只按文件字段解释（`entmode`、`ownerhandle`、`entities[]`、几何、`DIMENSION.block`），不按距离、层名或「孤立」改归属。

#### 不要

- 不把产品内容（命令、助手文案、演示图）沉进 `pkg/`。
- 不把别的模块的写法硬搬到当前目录。
- 不在页面层直接持久化或打开文档。
- 不手改 generated 文件：`*.g.dart`、`*.freezed.dart`、`lib/l10n/app_localizations*.dart`，除非任务明确要求。
- 不未经说明把文件内容拆到新文件。
- 不删除已有注释。

#### 收尾检查

- 是否保持了当前目录既有职责边界。
- 是否把产品编排写进了 `pkg/`。
- 是否把 chat 能力塞进了 CLI/MCP。
- 是否误改 generated 文件。

### 排查问题

排查 FanCAD 的运行、渲染或交互问题，一律通过 `fancad` MCP 操作和读取：用 `file` 打开/切换图纸，用 `draw` / `edit` 复现，用 `query` / `select` 读取对象，用 `print` 取当前画面，用 `perf` 读渲染与缓存统计。

严禁使用系统工具截图、移动或点击鼠标、模拟键盘、录屏等方式代替 MCP；MCP 不可用时先停下来报告，不要退回系统自动化。
