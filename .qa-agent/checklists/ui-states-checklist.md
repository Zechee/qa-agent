# Checklist: UI 状态（ui-states-checklist）

> 把 [Docs/03-验收标准框架.md §4.2](../../Docs/03-验收标准框架.md#42-ui-维度) 与 [acceptance-categories.md §2](./acceptance-categories.md#2-ui界面) 中"UI 维度"展开为 **8 大状态** 的可遍历检查清单。被 [skills/05-ui-audit.md](../skills/05-ui-audit.md) 在**每个 `route × viewport`** 上逐条触发并记录结果。**冲突时以 Docs/03 为准**，本文件随其更新。

---

## 1. 使用方式

- skill 05 在 `viewports = [375, 768, 1440]` 三个视口上、对 `profile.detectedRoutes[]` 中 `methods` 含 GET 的路由（即可视化页面），按本清单顺序遍历。
- 每条产出一项：
  ```json
  {
    "id": "UI-STATE-01",
    "route": "/todos",
    "viewport": 1440,
    "status": "Pass | Fail | Blocked | NotApplicable",
    "evidence": [
      { "kind": "screenshot",   "path": "screenshots/todos-1440-empty.png" },
      { "kind": "dom-snapshot", "path": "dom/todos-1440-empty.html" },
      { "kind": "console-log",  "path": "dom/todos-1440-empty.console.log" }
    ],
    "reason": null,
    "severity": "must | should"
  }
  ```
- 汇总到 `ui-audit.json.routes[].states[]`；`severity=must` 的 Fail 项被 skill 07 提升为 UI 审计阻塞项，参与 M3 verdict（见 [Docs/03 §3.2](../../Docs/03-验收标准框架.md#32-整体项目判定)）。
- 降级契约（与 [AGENTS.md §3](../AGENTS.md#3-能力自检开工前必做) 对齐）：
  - `browser-control` 缺失 → 整 skill 05 Blocked，本清单全部条目落 `Blocked`，reason `capability-missing:browser-control`。
  - `vision-judge` 缺失 → 仅依赖视觉判定的条目（每条在 §3 中标注 `detection: visual`）按各自 *降级路径* 处理；无降级路径则落 `Blocked`，reason `capability-missing:vision-judge`，不影响其他条目。
  - `knownClaims.supportsDarkMode=false` / `supportsI18n=false` / `supportsRTL=false`（由 skill 05 从 `profile.json` 与项目源码推断）→ 对应条目落 `NotApplicable`，reason `feature-not-claimed`，不计入失败率。
- 触发顺序：default → empty → loading → error → success → overflow → i18n → rtl → dark（保证后置状态的 mock 不污染前置）。
- 每条结束后必须把页面状态复原（清空 storage / 退出登录 / 关闭 emulate）。

## 2. 条目 schema

每条 YAML 块字段：

| 字段 | 说明 |
|-----|------|
| `id` | 规则编号，`UI-STATE-NN`，跨版本稳定 |
| `name` | 中文短名 |
| `trigger` | 如何制造该状态（清库 / 拦截网络 / 模拟超时 / emulate prefers-color-scheme 等） |
| `checkpoints` | 该状态下必须能在截图 / DOM 中看到的内容 |
| `failureCases` | 该状态下典型的失败现象（用于训练评审注意力） |
| `detection` | 检测层：`dom` \| `visual` \| `network` \| `media-query`；可多选数组 |
| `severity` | `must` \| `should`；`must` 项 Fail 进入 M3 verdict 阻塞项 |
| `fallback`（可选） | 主能力缺失时的降级方式 |

---

## 3. 检查项清单

### UI-STATE-01 default（默认首屏）

```yaml
id: UI-STATE-01
name: default 首屏可见
trigger: "页面 load 完成后立即截图，不做任何额外操作"
checkpoints:
  - "首屏内容不为白屏 / 不为单独的 spinner"
  - "顶级 h1 / 主导航 / 主按钮均可见"
  - "不出现 Lorem ipsum / TODO / xxx / undefined / [object Object]"
failureCases:
  - "页面加载完仍是骨架屏 / 永久 loading"
  - "导航或主按钮被裁切（视口过窄 + 未响应式处理）"
  - "出现未替换的占位文案"
detection: [dom, visual]
severity: must
fallback: "vision-judge 缺失时按 dom 层 grep（页面文本含 Lorem ipsum / TODO / undefined → Fail）"
```

### UI-STATE-02 loading（加载态）

```yaml
id: UI-STATE-02
name: 加载态有反馈
trigger: |
  用 browser-control 在数据请求上加 500-1500ms 延迟（route 拦截）或直接复用首次进入页面时的瞬态；
  在请求 pending 期间截图。
checkpoints:
  - "出现 spinner / skeleton / '加载中…' 文字 / 进度条 之一"
  - "加载期间主要交互区域不应可点击（按钮 disabled 或表单 readOnly）"
failureCases:
  - "无任何反馈：用户以为页面卡死"
  - "loading 文案以英文 'loading...' 默认值出现，与产品语言不符"
  - "loading 结束后状态未撤销（spinner 一直转）"
detection: [dom, visual, network]
severity: should
fallback: "vision-judge 缺失时按 dom 检测 spinner / skeleton / loading 文案节点"
```

### UI-STATE-03 empty（空态）

```yaml
id: UI-STATE-03
name: 空态有引导
trigger: "清空当前用户的列表数据（数据库或本地 storage），刷新页面"
checkpoints:
  - "出现空态提示文案（'还没有…' / 'No items yet' 之类）"
  - "提示文案应包含明确的下一步引导（CTA 按钮 / 输入框 / 提示语）"
failureCases:
  - "列表区域完全留白，用户不知道现在是空还是出错"
  - "仅显示 '[]' / '0 items'，无引导文案"
  - "空态文案以英文兜底，与其它中文文案不一致"
detection: [dom, visual]
severity: must
fallback: "vision-judge 缺失时按 dom 检测：列表节点为空时，同区域应至少存在 1 个含 '空 / 暂无 / empty / no items' 关键词的可见文本节点"
```

### UI-STATE-04 error（错误态）

```yaml
id: UI-STATE-04
name: 错误态友好
trigger: |
  对核心数据请求拦截返回 500 / 网络断开 / 提交一次会失败的表单（空必填 / 错误密码）；
  在错误显现后截图。
checkpoints:
  - "出现可读的中文错误提示（非堆栈 / 非英文错误码）"
  - "提示节点带 role=alert 或 aria-live"
  - "页面其他部分仍可操作（不应整页崩溃白屏）"
failureCases:
  - "页面被 Error Boundary 接管为 'Application error'"
  - "直接把后端堆栈 / TypeError 渲染到屏幕"
  - "错误提示仅 console 可见，UI 无任何变化"
detection: [dom, visual, network]
severity: must
```

### UI-STATE-05 success（成功反馈）

```yaml
id: UI-STATE-05
name: 成功操作有反馈
trigger: "完整执行一次成功的写操作（新增一条 todo / 注册成功 / 保存成功），在操作完成后截图"
checkpoints:
  - "结果反映在 UI 上（列表新增一行 / toast 出现 / 页面跳转）"
  - "如有 toast，3-5s 内自动消失或可手动关闭"
failureCases:
  - "请求成功（network 200）但 UI 无任何变化"
  - "toast 永不消失 / 反复弹出"
  - "成功后焦点丢失（无法继续键盘操作）"
detection: [dom, visual, network]
severity: should
```

### UI-STATE-06 长文本溢出

```yaml
id: UI-STATE-06
name: 长文本不破版
trigger: |
  造一条超长内容（标题 200 字 / 邮箱 80 字 / 列表项含连续无空格字符 50+），插入到列表或显示区；
  在 375 / 768 / 1440 三视口分别截图。
checkpoints:
  - "长文本被合理截断（ellipsis）或自动换行；不撑爆容器"
  - "横向滚动条只在用户预期处出现（不应整页横滚）"
  - "相邻元素布局不被挤压错位"
failureCases:
  - "长邮箱把整行撑出视口，出现横滚条"
  - "长 todo 文案与勾选框 / 删除按钮重叠"
  - "375 视口下文字溢出按钮，按钮变形"
detection: [dom, visual]
severity: must
fallback: "vision-judge 缺失时按 dom 检测：scrollWidth > clientWidth 的可视容器即视为溢出，判 Fail"
```

### UI-STATE-07 多语言（i18n）

```yaml
id: UI-STATE-07
name: 多语言切换正常
trigger: |
  仅当 knownClaims.supportsI18n=true 时执行；切换语言（如 zh → en）后刷新页面，在每种语言下截图。
checkpoints:
  - "全部可见文本随语言切换；不残留另一种语言"
  - "切换后 <html lang> 同步更新"
  - "不同语言下版式不破版（英文较长 / 中日韩字符宽度差异）"
failureCases:
  - "按钮 / 导航文案仍是默认语言"
  - "切换后部分页面 500 或回退到默认语言"
detection: [dom, visual]
severity: should
fallback: "knownClaims.supportsI18n=false → NotApplicable"
```

### UI-STATE-08 RTL

```yaml
id: UI-STATE-08
name: RTL 布局
trigger: |
  仅当 knownClaims.supportsRTL=true 时执行；emulate `dir=rtl`（或切换到阿拉伯语 / 希伯来语），刷新页面。
checkpoints:
  - "<html dir='rtl'>"
  - "主导航 / 列表项 / 表单 label 与控件方向镜像翻转"
  - "图标方向（箭头 / 返回键）也镜像"
failureCases:
  - "布局未翻转，文字与控件错位"
  - "图标方向未翻转，造成语义反向"
detection: [dom, visual]
severity: should
fallback: "knownClaims.supportsRTL=false → NotApplicable"
```

### UI-STATE-09 深色模式

```yaml
id: UI-STATE-09
name: 深色模式
trigger: |
  仅当 knownClaims.supportsDarkMode=true 时执行；emulate `prefers-color-scheme: dark` 或切换主题开关，刷新页面。
checkpoints:
  - "背景 / 文字 / 卡片配色整体翻转（无白底文字 / 白色卡片残留）"
  - "对比度仍满足 WCAG AA（与 [a11y-checklist.md A11Y-01](./a11y-checklist.md) 对齐）"
  - "焦点环 / 高亮色在深色下仍清晰可辨"
failureCases:
  - "切换后仅部分组件变深，整体出现明亮孤岛"
  - "深色背景上仍是深色文字（不可读）"
  - "图片 / 插画背景仍是白色，与深色页面割裂"
detection: [media-query, visual]
severity: must
fallback: |
  vision-judge 缺失时按 dom 启发式：grep tailwind.config / 全部 className，
  存在 `dark:` 变体的元素数 / 全部根容器元素数 < 0.2 → 视为"声称支持但未实施"，判 Fail；
  knownClaims.supportsDarkMode=false → NotApplicable
```

> 注：本清单刻意保留 9 个条目（default + 8 大状态），其中 default 是其余状态判定的基线；8 大状态对应 [Docs/03 §4.2](../../Docs/03-验收标准框架.md#42-ui-维度) 与本任务"empty / loading / error / success / 长文本溢出 / 多语言 / RTL / 深色模式"的要求。

---

## 4. 与上游的映射

| 本文件 id | acceptance-categories | Docs/03 §4.2 | severity | detection |
|---------|-----------------------|-------------|---------|-----------|
| UI-STATE-01 default | U-06 / F-05 | 关键页面不破版 | must | dom + visual |
| UI-STATE-02 loading | U-02 | 加载态、空态、错误态完整 | should | dom + visual + network |
| UI-STATE-03 empty   | U-03 | 加载态、空态、错误态完整 | must | dom + visual |
| UI-STATE-04 error   | U-04 / X-03 | 错误态友好 | must | dom + visual + network |
| UI-STATE-05 success | U-05 | 按钮、链接交互反馈 | should | dom + visual + network |
| UI-STATE-06 overflow | U-01 | 三视口不破版 | must | dom + visual |
| UI-STATE-07 i18n    | —   | （Docs/03 未单列，由本清单补） | should | dom + visual |
| UI-STATE-08 rtl     | —   | 同上 | should | dom + visual |
| UI-STATE-09 dark    | U-07 | 暗 / 亮色模式切换 | must | media-query + visual |

> `severity=must` 项合计 5 条：UI-STATE-01 / 03 / 04 / 06 / 09。任一 must Fail 即作为 UI 审计阻塞项进入 M3 verdict。

---

## 自测说明

- **回归靶子**：`.qa-agent/examples/sample-todo-app/`（M3 起埋设了 UI-BUG-A 深色模式断裂 / UI-BUG-B 焦点环消失 / UI-BUG-D 空态文案被移除）。
- **当前会话验证**：`browser-control=false` + `vision-judge=false`，本清单整体落 `Blocked` 是预期行为；skill 05 必须把 reason `capability-missing:browser-control` 写入 `ui-audit.json.routes[].states[]` 的所有条目，并在报告 §5 显式标注降级。
- **在具备 browser-control 的宿主上的预期**：sample-todo-app 全量遍历时，UI-STATE-09 在 `/`、`/login`、`/signup`、`/todos` 四个 route 全部 Fail（命中 UI-BUG-A）；UI-STATE-03 在 `/todos` 空态下 Fail（命中 UI-BUG-D，因为空态文案被删）；其余条目应 Pass / NotApplicable。命中率 ≥ 80% 即视为本清单工作。
- **回归触发条件**：本文件或 [a11y-checklist.md](./a11y-checklist.md) / [skills/05-ui-audit.md](../skills/05-ui-audit.md) 改动后必须重跑 sample-todo-app。
