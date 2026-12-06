# 命令架构重构方案

> 状态：关键决策已确认。`pkg/fancad_command/lib/` 已整体删除，按本文重建。
> 当前全仓仍有 215 个文件 import `fancad_command`，属于“故意编译不过”的中间状态。

## 1. 目标

命令层只做一件事：

```text
命令类型 + 参数 = 执行结果
```

没有流程、没有上下文、没有交互状态。交互流程属于 UI；UI、AI、MCP 都只是调用方，调用命令后各自消费 `CommandResult`。

## 2. 特别重要的注意点

以下边界是硬约束，后续实现和 review 都以此为准。

1. **`fancad_command` 包内只保留命令定义和注册。**
   - 包内允许：`CommandSpec`、`InputDecl`、`InputKind`、`Command`、`CommandParams`、`CommandResult`、`CommandRegistry`、纯参数编解码、JSON Schema。
   - `CommandDefinition.preview(document, partial, current)` 是允许的：它只返回 `fancad_core` 的 `OverlayShape`，是声明式几何反馈，不是流程，也不依赖 Flutter。
   - 包内禁止：`CommandContext`、`CommandServices`、`CommandSession`、`CommandRuns`、`CommandStep`、`CommandChain`、`Completer`、交互队列、等待 UI 的逻辑。
   - `CommandSession` 只允许存在于 app 的 services 层，作为轻量状态。

2. **命令就是一个调用。**
   - 命令不知道“当前输入到第几步”。
   - 命令不提问、不等待、不持有 session、不持有 presenter。
   - 缺参数由调用方处理，命令只接收完整参数并返回结果。

3. **流程只在 UI。**
   - 命令行、画布工具、表单各自收集参数。
   - 收集完成后调用 `Workspace.invoke(CommandCall)`。
   - hub 上关闭、按 Escape、取消绘制，都是 UI 自己结束本地流程，不需要通知 services 里的“命令会话”。

4. **session 是 services 里按 workspace/tab 存放的简单状态，不是框架。**
   - `CommandRuns` 只是一个持有 `Map<String, CommandSession>` 的轻量对象；UI 通过 `CommandView` 读 revision 快照，不建 stream、订阅树或事件总线。
   - `CommandSession` 只记：当前命令、已收集参数、当前输入。
   - UI 通过 `add / submit / skip / cancel` 推进；关闭 hub 就是 `cancel`，没有额外流程。
   - session 不持有 presenter、不感知 UI、不等待 UI；命令执行仍然是 `Command.execute(session, params)`。
   - AI / MCP 不创建 session，直接 `Workspace.invoke(CommandCall)`；缺参数直接失败。

5. **不传递上下文。**
   - 命令签名不接收 context / services / host ports 聚合对象。
   - 命令只需要 `DocumentSession`（作用对象）和 `CommandParams`（参数）。
   - 缩放、面板、审批、文件对话框等宿主能力通过**构造函数注入**；哪个命令需要就注入哪个，不做统一抽象。

6. **所有参数必须声明。**
   - 删除 `extras` / `raw`。
   - 命令需要的每个值都写进 `CommandSpec.inputs`。
   - 交互过程中产生、但不属于声明参数的值，提升为正式参数，不再保留“额外值”通道。
   - 删除 `handOff`。`interactive` 只作为“这个可选参数需要 UI 主动询问”的提示保留；它不是流程状态，非用户调用直接忽略。
   - 可选但命令离开它就做不了事的几何输入（插入点、目标实体、边界点、裁剪边）必须标 `interactive: true`；否则 session 会跳过它并让命令在空参数下执行。
   - `InputKind.entity` 是单选：点击对象后按 Enter 接受最近一次拾取；可选实体步骤在空选择上按 Enter 表示跳过。
   - `InputKind.selection` 接受整个选择集；可选选择步骤在空选择上按 Enter 表示跳过。
   - 可选的 `points` 用 `allowsEmpty: true` 表示“没有追加点也能结束”，例如 COPY 的额外目标、INSERT 的额外插入点、DIMCONTINUE 的后续原点；没有这个标记的 points 至少需要两个点。

7. **`Workspace.invoke(CommandCall)` 是唯一执行入口。**
   - UI 的 session 在参数齐了以后，最终也调用 `invoke`。
   - AI、MCP、扩展、测试直接调用 `invoke`。
   - 不再保留 `run` / `runHeadless` / `runExtension` 里的第二套执行语义；它们只能做 origin/source 的薄包装。

8. **删除旧框架，重新写，不在旧架构上打补丁。**
   - 旧包 `fancad_command_v2`、`fancad_command_runtime` 不再恢复。
   - `fancad_command` 从空目录重建，不复制旧 runtime 的 session/chain/context。
   - app 侧旧 interaction / presenter 先删后写。

9. **按组 port，不一次性铺开。**
   - 顺序：`file -> view -> query -> draw -> edit -> pro -> clipboard -> perf -> extension`。
   - 普通命令 1 个业务文件 + 测试。
   - 复杂命令最多 1 个 UI adapter。
   - 全仓 UI adapter 目标 ≤ 15。

10. **不要靠反复跑全量测试推进。**
    - 先删结构、再建骨架、再做垂直切片。
    - 每个阶段只跑相关测试；全量测试留到阶段收尾。

11. **AI 缺参数直接报错。**
    - 不再把缺的几何参数交给十字光标。
    - `Workspace.invoke` 返回 `failed`，消息明确指出缺少哪个参数。
    - 是否重试、是否让用户补，由 AI / MCP 调用方自己决定。

12. **`fancad_command` 里的数据对象用 Freezed 定义。**
    - `CommandSpec`、`InputDecl`、`CommandParams`、`CommandResult` 统一 `@freezed`，生成 `copyWith`、`==`、`hashCode`。
    - `CommandResult` 用 Freezed union 保留 `CommandResult.ok / cancelled / failed` 和通用构造，调用方不用改。
    - services 里的 session 快照、Riverpod state、测试断言可以直接持有这些对象，不再手写相等或复制逻辑。
    - 枚举（`InputKind`、`CommandStatus`、`CommandRisk`、`AiExposure`）保持普通 `enum`。
    - `CommandDefinition` / `HandlerCommand` 是行为对象，不用 Freezed。

## 3. 目标调用链

```text
UI
  │  add / submit / skip / cancel
  ▼
Workspace.sessionFor(tabId)        AI / MCP
  │  （普通 Map 里的 CommandSession）   │
  │                                    │ 完整参数
  └──────────────┬─────────────────────┘
                 ▼
          Workspace.invoke(CommandCall)
                 │ 解析命令 + 解码参数
                 ▼
          Command.execute(session, params)
                 ▼
             CommandResult
                 │
                 ├─ UI：写 history / 显示提示 / 刷新面板
                 ├─ AI：作为工具结果
                 └─ MCP：序列化为响应
```

## 4. `fancad_command` 目标结构

```text
pkg/fancad_command/
  pubspec.yaml
  lib/
    fancad_command.dart
    src/
      command.dart      CommandSpec / InputDecl / InputKind / Command（Freezed 值对象）
      params.dart       CommandParams（Freezed）
      result.dart       CommandResult（Freezed union）/ CommandStatus
      registry.dart     CommandRegistry / DuplicateCommandException
      codec.dart        parse / decode / encode（纯函数）
      schema.dart       JSON Schema（MCP / AI 共用）
```

不进入包的内容：

- 任何 UI 概念：prompt、candidate、presenter、adapter、input sink
- 任何流程概念：session、phase、current input、skip、cancel step
- 任何宿主能力：zoom、panel、approval、file dialog、render stats

## 5. 命令契约

当前建议签名：

```dart
abstract class Command {
  CommandSpec get spec;

  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams params,
  );
}
```

说明：

- `session` 是这次命令作用的图纸，不是上下文。
- `params` 只包含声明参数和 `ChangeSource`。
- 宿主能力通过构造函数注入，例如：

```dart
class ViewZoomInCommand extends Command {
  const ViewZoomInCommand(this.view);
  final ViewHost view;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams params) =>
      view.zoomBy(1.25);
}
```

## 6. UI 侧职责

- 命令行：把输入解析成参数；缺参数时由命令行自己提示；完整后调用 `invoke`。
- 画布：点、窗口、选择集等由画布工具收集；收集完成后一次性调用 `invoke`。
- AI / MCP：参数齐了就执行；缺参数返回 `cancelled` / `failed`，由调用方决定重试或问人。
- 不再有“AI 缺几何参数 → services 挂着等十字光标”的隐式流程；需要的话由 UI 显式接管。

### 6.1 预览归命令，采集归 screen

- 预览写在 `CommandDefinition.preview` 里，和执行同一个文件、同一套 `EditOperations`，避免“预览和结果不一致”。
- `DeclaredInputsOperation` 对 point / distance / window / selection / entity 直接调用命令的 preview；对 angle / number / text / confirm 这类命令行输入，用 `PreviewHoldTool` 让预览在输入期间继续显示。
- 任意命令只要把 `points` 标为 `interactive: true`，就自动获得循环拾取（`lib/screen/commands/point_run.dart`），不需要按命令 id 登记。LINE、POLYLINE、SPLINE、LEADER 共用它；COPY / INSERT / DIMCONTINUE 的追加点用 `allowsEmpty: true` 允许零追加结束。
- presenter 只按当前声明切换 `DeclaredInputsOperation` 和 `PointRunOperation`；没有 `commandId -> operation` 注册表，也不需要为普通命令建 screen 文件。
- 新增命令默认自动获得画布交互；只有需要声明表达不了的局部撤销或一次性提交多个非 points 值时，才加一个 operation。
- 复杂的、重写事件循环的 adapter 仍控制在每命令最多 1 个。

## 7. app 侧删除/重写清单

删除：

- `lib/models/command_session.freezed.dart`（如不再需要）
- 旧 `lib/screen/commands/presenters/` 目录（已按新 UI 流程重写为 `lib/screen/commands/`）

保留/重写：

- `lib/services/command/command_call.dart`：作为 `invoke` 的调用数据。
- `lib/services/command/command_runs.dart`：持有 `Map<String, CommandSession>` 和 revision 计数，不是 runner。
- `lib/services/command/command_session.dart`：只做参数收集状态；`Completer` 仅用于让 `run` 返回结果，不等待 UI、不持有 presenter。
- `lib/services/workspace.dart`：`invoke` 负责一次执行。
- `lib/models/command_session.dart`：只留 UI 需要的快照，不做复杂状态机。
- `lib/screen/command_line/`：命令行调用 session 的 `add / skip / cancel`。
- `lib/screen/workspace/`：画布工具调用 session 的 `submit` / `cancel`。

## 8. 迁移顺序

1. 从空目录重建 `fancad_command` 最小骨架。
2. 重写 `Workspace.invoke`，只做 resolve + decode + execute + result。
3. 把 app 侧 session/runner 简化成 `Map<String, CommandSession>`，删除 runner、stream、复杂 model。
4. 先跑通垂直切片：
   - `file.new`
   - `query.entities`
   - `draw.circle`（完整参数）
   - `draw.line`（完整参数）
   - `edit.erase`
5. 再补 UI 收集层：
   - 命令行补参
   - 画布点/窗口/选择集
6. 按组 port，并补 manifest parity。

## 9. 验收标准

- `pkg/fancad_command` 中没有 context / services / session / chain / step。
- `Workspace.invoke` 不持有 `Completer`，不等待 UI；`Completer` 只在 session 内部用于把结果交回调用方。
- 任意入口都用同一套 `Command.execute`。
- UI 关闭/取消不会留下 services 里的悬挂会话。
- 命令缺参数时，行为由调用方决定，而不是由命令层隐式等待。
- 普通命令 1 个业务文件 + 测试；复杂命令最多 1 个 UI adapter。
- 预览属于命令（`CommandDefinition.preview`）；screen 只按当前声明切换 `DeclaredInputsOperation` 和通用的 `PointRunOperation`，没有命令 id 白名单。

## 10. 已确认的决定

1. **命令签名**：`execute(DocumentSession session, CommandParams params)`。`session` 是作用对象，不是上下文。
2. **宿主能力**：构造函数注入。需要什么注入什么，不建统一 host 层。
3. **参数**：彻底去掉 `extras` / `raw` / `handOff`；所有值都在 `CommandSpec.inputs` 声明。`interactive` 只表示“这个可选参数需要 UI 主动询问”，不是流程状态。
4. **AI 缺参数**：直接 `failed`，消息写明缺哪个参数；不交给十字光标，不创建等待中的 session。
5. **session 存放**：services 里按 tab 用普通 `Map<String, CommandSession>` 存，由轻量 `CommandRuns` 持有；不建 stream / 订阅树 / 事件总线。
6. **数据对象**：`fancad_command` 的 `CommandSpec`、`InputDecl`、`CommandParams` 用 Freezed 定义，便于 services / Riverpod / 测试直接比较和复制。

## 11. 预览覆盖与遗留

预览只负责“当前光标会生成什么几何”，不是所有命令都必须有。

已经有预览的部分：

- 光标驱动的绘制/编辑：直线、矩形、圆、圆弧、多边形、椭圆、样条、多段线、点、圆环、插入、文字、标注、填充边界、修剪、延伸、圆角、倒角、阵列、移动、复制、旋转、缩放、镜像、偏移、对齐、打断、测量、窗口缩放、视口。
- `draw.leader`、`draw.polyline`、`draw.spline` 的连续点由通用 `PointRunOperation` 提供橡皮筋，不需要命令再写一份。
- `query.distance`、`query.angle`、`query.id` 也会画出测量辅助线。

不需要预览的部分：

- 文件、图层、布局管理、查询、设置、扩展、性能类命令：没有画布几何。
- 仅选择集的编辑命令（ERASE、EXPLODE、JOIN、CHPROP 等）：选中对象已经由 selection watcher 高亮，不再重复 ghost。
- 纯数值/属性编辑（DIMSTYLE、TEXTSTYLE、ARRAY、POLYLINE WIDTH、HATCH 属性、ATTEDIT 等）：没有光标几何，只有表单。
- `print.export`、`layout.update`、`layout.vp*`、`xref.attach` 的 point 参数是 API 可选的定位参数，不是交互步骤。

明确的遗留项，按优先级：

1. `edit.fillet` / `edit.chamfer` 的 `pick2` 仍默认第二条线的中点；需要决定是否也标成 interactive。
2. `edit.lengthen` 的 `total` / `delta` 仍是命令行输入；如果要拖拽长度，需要单独的 operation。
3. `edit.hatch`、`edit.attdef`、`edit.textObject`、`annot.*` 属于属性编辑；如果要预览，应做“样例预览”而不是光标预览。
4. 扩展命令（JS）没有声明式 `preview`，只能走通用输入；需要单独设计扩展预览协议。
5. `draw.attdef` 目前只预览 tag 文字；prompt / default value 的多行排版还未表达。
6. `edit.polarArray` 和 `edit.minsert` 已经把几何参数移到插入点之前，以便插入点可以预览；文档和交互顺序需要同步确认。
