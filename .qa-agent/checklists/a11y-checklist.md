# Checklist: 可访问性（a11y-checklist）

> 把 [Docs/03-验收标准框架.md §4.3](../../Docs/03-验收标准框架.md#43-可访问性a11y) 与 [acceptance-categories.md §3](./acceptance-categories.md#3-a11y可访问性) 的 a11y 维度落地为可被 [skills/05-ui-audit.md](../skills/05-ui-audit.md) 逐条执行的检查清单。**冲突时以 Docs/03 为准**，本文件随其更新。

---

## 1. 使用方式

- skill 05 在每个 `route × viewport` 上遍历本清单，按 `detectionLayer` 决定执行方式，每条产出：

  ```json
  {
    "id": "A11Y-01",
    "status": "Pass | Fail | Blocked",
    "wcag": "1.4.3",
    "severity": "must | should",
    "detection": "axe | dom | visual | keyboard | media-query",
    "evidence": [
      { "kind": "axe-violation", "ruleId": "color-contrast", "nodes": ["main > h1"] },
      { "kind": "screenshot",    "path": "screenshots/<route>-<viewport>-A11Y-01.png" }
    ],
    "reason": null
  }
  ```

- 全部条目汇总进 `ui-audit.json.routes[].a11yIssues[]`；其中 `severity=must` 的 Fail 项被 skill 07 提升为 UI 审计阻塞项，参与 M3 verdict（见 [Docs/03 §3.2](../../Docs/03-验收标准框架.md#32-整体项目判定)）。
- 降级契约（与 [AGENTS.md §3](../AGENTS.md#3-能力自检开工前必做) 对齐）：
  - `browser-control` 缺失 → 本清单全部条目落 `Blocked`，reason `capability-missing:browser-control`，整 skill 05 同步降级。
  - `vision-judge` 缺失 → `detectionLayer=visual` 的条目按各条目 §3 中标注的 *降级路径* 处理；无降级路径的落 `Blocked`，reason `capability-missing:vision-judge`，不影响其他层。
  - 用户在 `qa-agent.config.yaml.audit.a11y.enabled=false` → 全部条目落 `Skipped`，reason `user-skipped`。
- 扫描范围：默认排除 `node_modules/**`、`.qa-agent/**`、`dist/**`、`build/**`、`.next/**`。

---

## 2. 检查项 schema

每条 YAML 块字段：

| 字段 | 说明 |
|------|------|
| `id` | 规则编号，`A11Y-NN`，跨版本稳定 |
| `name` | 中文短名 |
| `wcag` | WCAG 2.1 编号 + 级别（如 `1.4.3 AA`） |
| `severity` | `must` \| `should`；`must` 项 Fail → 进入 M3 verdict 阻塞项 |
| `detectionLayer` | `axe` \| `dom` \| `visual` \| `keyboard` \| `media-query`（可多选数组） |
| `method` | 可执行检测描述：axe 规则 id / DOM 选择器 / 视觉判定 / 键盘操作序列 |
| `passWhen` | 通过条件 |
| `failExample` | 一个会判 Fail 的最小片段 / 现象 |
| `fixHint` | 修复建议（写进报告 `suggestion` 字段） |
| `fallback`（可选） | 当主能力缺失时的降级方式 |

> 「axe 规则 id」只是公开的规则编号约定（如 `color-contrast`），用于命名一致；具体由宿主选择实现，本文件不绑定任何工具。

---

## 3. 检查项清单

### A11Y-01 颜色对比度

```yaml
id: A11Y-01
name: 颜色对比度
wcag: 1.4.3 AA
severity: must
detectionLayer: [axe]
method:
  axeRule: color-contrast
  passWhen: "正文文本对比度 ≥ 4.5:1；≥ 18pt 或 ≥ 14pt 粗体的大字 ≥ 3:1"
failExample: "浅灰 #B8B8B8 文字位于白色 #FFFFFF 背景，对比度仅 2.3:1"
fixHint: "把正文色加深到至少 #595959 / #4B5563；或把背景换成中性灰使对比度 ≥ 4.5:1"
```

### A11Y-02 非装饰图片有 alt

```yaml
id: A11Y-02
name: 非装饰图片有 alt
wcag: 1.1.1 A
severity: must
detectionLayer: [axe, dom]
method:
  axeRule: image-alt
  domSelector: "img:not([alt]), img[alt='']:not([role='presentation']):not([aria-hidden='true'])"
  passWhen: "所有非装饰 <img> 都有非空 alt；装饰图 alt='' 且配合 role=presentation 或 aria-hidden"
failExample: '<img src="/hero.jpg">  <!-- 无 alt -->'
fixHint: '为承载信息的图片写一句话描述：<img src="/hero.jpg" alt="Founding team in 2024">；纯装饰图加 alt="" role="presentation"'
```

### A11Y-03 表单控件有可编程 label

```yaml
id: A11Y-03
name: 表单控件有可编程 label
wcag: 3.3.2 A / 4.1.2 A
severity: must
detectionLayer: [axe, dom]
method:
  axeRule: [label, select-name]
  domSelector: "input:not([type='hidden']):not([type='submit']):not([type='button']),textarea,select"
  passWhen: "每个表单控件满足以下任一：① 与 <label for> 关联；② 有 aria-label；③ 有 aria-labelledby 指向可见元素"
failExample: |
  <input type="email" placeholder="Email" />   <!-- 仅 placeholder 不算 label -->
fixHint: '为控件添加 <label for="email">Email</label> 或 aria-label="Email"；placeholder 不能替代 label'
```

### A11Y-04 focus ring 可见

```yaml
id: A11Y-04
name: focus ring 可见
wcag: 2.4.7 AA
severity: must
detectionLayer: [visual, dom]
method:
  visual: "用 browser-control 模拟 Tab 键依次聚焦每个交互元素并截图，与无焦点态截图对比；任一交互元素聚焦后视觉上无可辨识的轮廓/底色/阴影差异 → Fail"
  domHeuristic: |
    在全部样式文件中 grep `outline\s*:\s*(none|0)` 命中位置，
    且同一选择器或其后代未出现 `:focus-visible` / `:focus` 的替代视觉样式（box-shadow / border / outline / background）
  passWhen: "所有键盘可达元素在聚焦态有清晰可辨的视觉指示；颜色对比度 ≥ 3:1（WCAG 2.4.11 推荐）"
failExample: "* { outline: none } 且未提供任何 :focus 视觉替代"
fixHint: "为 :focus-visible 提供 outline 或 box-shadow；禁止全局 outline:none 而不补救"
fallback: "vision-judge 缺失时按 domHeuristic 判定，命中即 Fail；纯 DOM 也无法判定则落 Blocked，reason capability-missing:vision-judge"
```

### A11Y-05 键盘可达：Tab 顺序合理

```yaml
id: A11Y-05
name: 键盘可达 - Tab 顺序合理
wcag: 2.1.1 A / 2.4.3 A
severity: must
detectionLayer: [keyboard, dom]
method:
  keyboardSequence:
    - "页面 load 完成后，反复按 Tab 直到焦点循环回起点，记录每步 document.activeElement 的选择器与可见坐标"
    - "对比 DOM 视觉顺序（自上而下、自左而右）；任何跳跃 > 1 个视觉行、或跳过明显交互元素（button/a/input） → Fail"
    - "再按 Shift+Tab 反向验证一次"
  domCheck: "扫描 tabindex 属性，存在 tabindex > 0 → 直接 Fail（破坏自然顺序）"
  passWhen: "焦点能到达所有交互元素；顺序与视觉一致；无正数 tabindex；无键盘陷阱"
failExample: "Tab 跳过侧边栏导航直接落到底部页脚；或弹层打开后 Tab 仍能聚焦背景内容"
fixHint: "移除正数 tabindex；用 DOM 顺序控制阅读顺序；模态打开时实现 focus trap"
```

### A11Y-06 Esc 关闭模态 / 抽屉

```yaml
id: A11Y-06
name: Esc 关闭模态 / 抽屉
wcag: 2.1.1 A / 2.1.2 A
severity: must
detectionLayer: [keyboard]
method:
  keyboardSequence:
    - "对每个 role=dialog / aria-modal=true / 抽屉触发器：① 用鼠标或键盘触发打开 ② 截图记录开启态 ③ 按 Esc"
    - "断言：模态消失（DOM 移除或 aria-hidden=true）且焦点回到触发元素"
  passWhen: "所有模态/抽屉对 Esc 响应正确且焦点正确归还"
failExample: "登录弹窗打开后 Esc 无反应，需点击叉号才能关闭"
fixHint: "在模态根元素监听 keydown.Escape；关闭后调用 triggerEl.focus()"
```

### A11Y-07 Enter / Space 触发按钮

```yaml
id: A11Y-07
name: Enter / Space 触发按钮
wcag: 2.1.1 A / 4.1.2 A
severity: should
detectionLayer: [keyboard]
method:
  keyboardSequence:
    - "对首屏所有 role=button / <button> / 含 onClick 的可聚焦元素：聚焦 → 发送 Enter，断言对应行为发生（导航 / 状态变化 / 网络请求）"
    - "对 role=button（非原生 <button>）：再发送 Space 重复一次"
  passWhen: "原生 <button> 在 Enter 与 Space 上均生效；自定义 role=button 元素同样生效"
failExample: '<div onClick={open}>Open</div>   <!-- 无 role、无键盘支持 -->'
fixHint: "优先用 <button>；若必须用 div，需 role='button' tabindex=0 并监听 keydown(Enter/Space)"
```

### A11Y-08 ARIA role / name 合理

```yaml
id: A11Y-08
name: ARIA role / name 合理
wcag: 4.1.2 A
severity: should
detectionLayer: [axe]
method:
  axeRule: [aria-roles, aria-valid-attr, aria-valid-attr-value, button-name, link-name]
  passWhen: "无未知 role；交互元素均有 accessible name；ARIA 属性值合法"
failExample: '<button></button>  <!-- 无 text、无 aria-label，screen reader 读不到 -->'
fixHint: "为图标按钮加 aria-label；优先使用语义化 HTML 标签代替自造 role"
```

### A11Y-09 表单错误提示可达

```yaml
id: A11Y-09
name: 表单错误提示可达
wcag: 3.3.1 A / 4.1.3 AA
severity: must
detectionLayer: [dom, keyboard]
method:
  trigger: "对每个表单，故意提交一次会失败的数据（空必填 / 非法邮箱 / 错误密码）"
  domCheck:
    - "页面出现 [role='alert'] 或 aria-live='assertive'|'polite' 节点，文本包含错误描述"
    - "出错的输入框通过 aria-describedby 指向错误文本节点；或错误文本作为 <label> 的子元素"
    - "出错的输入框 aria-invalid='true'"
  passWhen: "错误提示对屏幕阅读器可达，且与对应控件有可编程关联"
failExample: "提交失败仅红字气泡 toast；输入框无 aria-invalid，错误文本与输入框无 aria 关联"
fixHint: "错误容器加 role='alert' 或 aria-live='polite'；输入框加 aria-invalid='true' aria-describedby='<errorId>'"
```

### A11Y-10 尊重 prefers-reduced-motion

```yaml
id: A11Y-10
name: 尊重 prefers-reduced-motion
wcag: 2.3.3 AAA
severity: should
detectionLayer: [media-query, visual]
method:
  emulate: "用 browser-control 将 prefers-reduced-motion 设为 reduce，重新加载首屏"
  staticCheck: "grep 全部样式：必须存在 @media (prefers-reduced-motion: reduce) { … } 块，且其中关闭/缩短了 transition / animation"
  visual: "对比 reduce 模式与默认模式的首屏短视频或截图序列；reduce 模式下动画应被显著缩短或移除"
  passWhen: "样式中存在 reduced-motion 媒体查询，且视觉上动画被关闭/缩短"
failExample: "无 @media (prefers-reduced-motion)；reduce 模式下 hero 仍有持续视差/弹跳动画"
fixHint: '增加 @media (prefers-reduced-motion: reduce) { *, *::before, *::after { animation-duration: 0.01ms !important; transition-duration: 0.01ms !important; } }'
fallback: "vision-judge 缺失时仅按 staticCheck 判定（样式中是否声明 reduced-motion 媒体查询）"
```

### A11Y-11 heading 层级与唯一 h1

```yaml
id: A11Y-11
name: heading 层级与唯一 h1
wcag: 1.3.1 A / 2.4.6 AA
severity: should
detectionLayer: [axe, dom]
method:
  axeRule: [heading-order, page-has-heading-one]
  domSelector: "h1, h2, h3, h4, h5, h6"
  passWhen: "每个页面恰好 1 个 <h1>；heading 层级不跳级（如 h2 直接跳到 h4）"
failExample: "页面无 <h1>，或同一页面出现 3 个 <h1>"
fixHint: "每页一个 <h1> 表达页面主题；子区块按 h2 → h3 → h4 依次展开"
```

### A11Y-12 语言声明

```yaml
id: A11Y-12
name: 语言声明 <html lang>
wcag: 3.1.1 A
severity: should
detectionLayer: [dom]
method:
  domSelector: "html[lang]"
  passWhen: "<html> 含非空 lang 属性，且值为合法 BCP-47 语言标签（如 en / zh-CN / ja）"
failExample: '<html>  <!-- 缺 lang -->'
fixHint: '在根模板设置 <html lang="zh-CN">；多语言站点根据当前 locale 动态设置'
```

---

## 4. 与上游的映射

| 本文件 id | Docs/03 §4.3 条目 | acceptance-categories | WCAG | severity |
|----------|-------------------|----------------------|------|----------|
| A11Y-01 | 颜色对比度 WCAG AA | A-03 | 1.4.3 AA | must |
| A11Y-02 | 图片有 alt        | A-01 | 1.1.1 A  | must |
| A11Y-03 | 表单控件有 label  | A-02 | 3.3.2 / 4.1.2 | must |
| A11Y-04 | （Docs/03 未单列，由用户在 M3 任务补） | —   | 2.4.7 AA | must |
| A11Y-05 | 键盘可达（Tab 顺序合理） | A-04 | 2.1.1 / 2.4.3 | must |
| A11Y-06 | （用户在 M3 任务补：Esc） | —   | 2.1.1 / 2.1.2 | must |
| A11Y-07 | （用户在 M3 任务补：Enter/Space） | —   | 2.1.1 / 4.1.2 | should |
| A11Y-08 | 主要交互有 ARIA 标注 | A-05 | 4.1.2 A | should |
| A11Y-09 | （用户在 M3 任务补：表单错误可达） | A-06 | 3.3.1 / 4.1.3 | must |
| A11Y-10 | （用户在 M3 任务补：reduced-motion） | —   | 2.3.3 AAA | should |
| A11Y-11 | —                | —    | 1.3.1 / 2.4.6 | should |
| A11Y-12 | —                | —    | 3.1.1 A  | should |

> `severity=must` 项合计 7 条：A11Y-01、A11Y-02、A11Y-03、A11Y-04、A11Y-05、A11Y-06、A11Y-09。任一 must 项 Fail 即作为 UI 审计阻塞项进入 M3 verdict（[Docs/03 §3.2](../../Docs/03-验收标准框架.md#32-整体项目判定)）。
