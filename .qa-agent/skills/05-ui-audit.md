# Skill 05: UI 审计（UI Audit）

> 状态：M3 完整版（覆盖 `web-frontend` / `web-fullstack`；API / CLI / Library 项目 → 全 skill 落 `NotApplicable` 并写入 `state.json`）。**本 skill 是 7 步流程的第五步**，在 skill 04 的功能测试之后、skill 06 的 AI 味检测之前执行；产出 `ui-audit.json` + `screenshots/*.png` + `dom/*.html`，并向报告 §5 注入 `{{uiAuditSection}}` 片段。

---

## 目标

在 **3 个固定视口（375 / 768 / 1440）** 下，按 `route × viewport × state` 三轴遍历项目可视化页面：

1. 用 [checklists/ui-states-checklist.md](../checklists/ui-states-checklist.md) 覆盖 9 类 UI 状态（default + empty / loading / error / success / overflow / i18n / rtl / dark）。
2. 用 [checklists/a11y-checklist.md](../checklists/a11y-checklist.md) 覆盖 12 项 a11y 规则，按 `detection` 字段分流到 axe / dom / visual / keyboard / media-query 五条检测层。
3. 所有结论必须以 **截图 + DOM 快照 + console log** 三种证据之一为根；无证据 → `Blocked`，不允许"看起来没问题"式 Pass。

---

## 输入

1. `.qa-agent/run/<ts>/profile.json`
   - `productType` ∈ `{web-frontend, web-fullstack, api, cli, library}`：非 web → 整 skill `NotApplicable`。
   - `detectedRoutes[]`：仅取 `methods` 含 `GET` 且非 `/api/*` 的可视化路由。
   - `knownClaims.{supportsDarkMode, supportsI18n, supportsRTL}`：决定 UI-STATE-07/08/09 是否 `NotApplicable`。
2. `.qa-agent/run/<ts>/launch.json` —— 取 `port`、`baseUrl`；`stopped=true` → 整 skill `Blocked`，reason `launch-failed`。
3. `.qa-agent/run/<ts>/capabilities.json` —— `browser-control` / `vision-judge` 状态决定降级路径。
4. `.qa-agent/run/<ts>/config.resolved.json` —— 取 `audit.viewports`（默认 `[375,768,1440]`，可被覆盖）、`audit.skipRoutes[]`、`testCredentials`。
5. [checklists/ui-states-checklist.md](../checklists/ui-states-checklist.md)
6. [checklists/a11y-checklist.md](../checklists/a11y-checklist.md)
7. [prompts/visual-judge.md](../prompts/visual-judge.md) —— 仅在 `vision-judge=true` 时加载

## 工具要求

- 必需：`read-file`、`write-file`、`browser-control`
- 可选：`vision-judge`（缺失走 §降级 b）、`run-command`（用于本地 axe-core 注入或截图后处理）
- 严禁本 skill 直接调用网络外部 API；所有视觉判定必须经由 [prompts/visual-judge.md](../prompts/visual-judge.md) 出口。

---

## 步骤

### 1. 前置检查

- `productType ∈ {api, cli, library}` → 写 `ui-audit.json = {status:"NotApplicable", reason:"non-web-project"}`，跳到 §输出。
- `launch.json.stopped=true` → 写 `ui-audit.json = {status:"Blocked", reason:"launch-failed", routes:[]}`，跳到 §输出。
- `capabilities.browser-control=false` → §降级 a。
- 解析 `viewports`（默认 `[375,768,1440]`）与"目标路由集合"：
  - 取 `detectedRoutes[]` 中 `methods` 含 GET 的、且不以 `/api/` 开头的、且未被 `audit.skipRoutes[]` glob 命中的。
  - 上限 8 条（更多时按 `/`→`/login`→`/signup`→列表页→详情页 优先级截断；超出部分写入 `meta.skippedRoutes[]`）。

### 2. 准备能力上下文

```json
// context 对象，贯穿所有 route × viewport
{
  "baseUrl": "http://localhost:3100",
  "viewports": [375, 768, 1440],
  "creds": { "email": "...", "password": "..." },
  "knownClaims": { "supportsDarkMode": false, "supportsI18n": false, "supportsRTL": false },
  "visionAvailable": false
}
```

### 3. 遍历 route × viewport

对每条 route、每个 viewport：

1. **登录态准备**：路由属于"需登录"区（`profile.json.routes[].requiresAuth=true`）→ 先访问 `/login` 用 `creds` 登录，记录 cookie；否则跳过。
2. **resize 视口** → `browser-control.emulate({ width, height: 1024 })`。
3. **执行 UI 状态遍历**：按 [ui-states-checklist §1](../checklists/ui-states-checklist.md#1-使用方式) 顺序触发 9 个状态：
   - 每个状态：执行 `trigger`，等待网络稳定（max 3s），截图到 `screenshots/<route-slug>-<viewport>-<stateId>.png`，DOM 存 `dom/<route-slug>-<viewport>-<stateId>.html`，控制台错误存 `dom/<route-slug>-<viewport>-<stateId>.console.log`。
   - 按 `checkpoints` / `failureCases`、按 `detection` 分流到 §3.1（dom）/ §3.2（visual）/ §3.3（network）/ §3.4（media-query）。
   - 写一项 `routes[i].states[]`，schema 见 [ui-states-checklist §1](../checklists/ui-states-checklist.md#1-使用方式)。
4. **执行 a11y 遍历**（仅在 viewport=1440 时跑一次，避免 ×3 冗余）：
   - 对该 route 按 [a11y-checklist.md](../checklists/a11y-checklist.md) 12 条规则逐条评估，按 `detection` 分流到 §3.1/§3.2/§3.5。
   - 写一项 `routes[i].a11y[]`，schema：
     ```json
     {
       "id": "A11Y-01",
       "status": "Pass | Fail | Blocked | NotApplicable",
       "evidence": [{ "kind": "axe-violation|dom-snapshot|screenshot|keyboard-trace", "path": "..." }],
       "reason": null,
       "severity": "must | should"
     }
     ```

#### §3.1 DOM 检测层

- 通过 `browser-control.evaluate()` 抓取需要的 DOM 片段，正则 / querySelector 校验。
- 适用：UI-STATE-01 占位文案、UI-STATE-03 空态文案、UI-STATE-06 `scrollWidth > clientWidth`、UI-STATE-07 `<html lang>`、UI-STATE-08 `<html dir>`，A11Y-02 `<img alt>`、A11Y-03 `<label>`、A11Y-04 `<button aria-*>`、A11Y-06 标题层级、A11Y-09 表单 fieldset 等。

#### §3.2 Visual 检测层

- 截图 → 调用 [prompts/visual-judge.md](../prompts/visual-judge.md)，把当前 route × viewport × state 的截图与"该层适用规则子集"喂给视觉评审，回填到 `evidence[]`。
- `vision-judge=false` → 走 §降级 b（按规则 `fallback` 字段处理）。
- 适用：UI-STATE-09 深色模式整体观感、A11Y-01 视觉对比度（fallback：dom 抓取 `color` / `background-color` 计算 WCAG 比值）、AT-06/07/08 视觉构图（由 skill 06 调用，本 skill 不重复）。

#### §3.3 Network 检测层

- 通过 `browser-control` 的请求拦截，对核心 API 注入 500 延迟 / 返回 500，观察 UI 反馈。
- 适用：UI-STATE-02 loading、UI-STATE-04 error。

#### §3.4 Media-query 检测层

- `browser-control.emulate({ colorScheme: 'dark' })` / `browser-control.emulate({ reducedMotion: 'reduce' })`，再截图与 DOM。
- 适用：UI-STATE-09、A11Y-12（prefers-reduced-motion 尊重）。

#### §3.5 Keyboard 检测层

- 用 `browser-control.press('Tab')` 序列遍历所有可聚焦元素，记录 `document.activeElement` 轨迹到 `dom/<route-slug>-keyboard.json`，并截屏当前焦点高亮。
- 适用：A11Y-05 焦点环可见、A11Y-09 焦点不丢失、A11Y-10 跳过链接。
- `vision-judge=false` 时焦点环判定走 dom 启发式：computed style `outline-style != 'none' || box-shadow contains ring`。

### 4. 汇总打分

- `routes[i].score`：
  ```
  pass = count(status="Pass")
  fail = count(status="Fail")
  na   = count(status="NotApplicable")
  total = pass + fail   // Blocked 不进分母，记入 meta.blockedCount
  score = round(pass / total * 100)
  ```
- `summary.score` = 所有 route 加权平均（权重 = 该 route 适用条目数）。
- `summary.mustFails` = 所有 `severity=must` 且 `status=Fail` 的条目数。
- `summary.verdictHint`：
  | mustFails | verdictHint |
  |----------|-------------|
  | ≥ 3 | `blocked` |
  | 1-2 | `caveat` |
  | 0   | `pass`    |

### 5. 写入产物

- `.qa-agent/run/<ts>/ui-audit.json`（schema 见 §输出）。
- `screenshots/`、`dom/` 下的截图与快照。
- 把 `state.json.ui-audit = { score, mustFails, verdictHint, blocked: 0|N }` 追加。
- 生成报告片段 `report-fragments/ui-audit.md`（被 skill 07 注入 `{{uiAuditSection}}`），结构：
  - 总分 + verdictHint
  - 表格：route × viewport × must-Fail 数
  - "Top 3 必修问题"列表（按 severity + 命中数排序）
  - "降级说明"段：如有 `meta.degradations[]` 全部列出

---

## 输出

`ui-audit.json` schema：

```json
{
  "status": "Pass | Fail | Blocked | NotApplicable",
  "reason": null,
  "summary": {
    "score": 72,
    "mustFails": 2,
    "verdictHint": "caveat",
    "viewports": [375, 768, 1440],
    "routes": ["/", "/login", "/signup", "/todos"]
  },
  "routes": [
    {
      "route": "/todos",
      "viewport": 1440,
      "score": 60,
      "states": [ /* UI-STATE-NN 条目 */ ],
      "a11y":   [ /* A11Y-NN 条目 */ ]
    }
  ],
  "meta": {
    "degradations": ["vision-judge-missing", "browser-control-missing"],
    "skippedRoutes": [],
    "blockedCount": 0,
    "generatedAt": "2026-05-22T20:00:00Z"
  }
}
```

`report-fragments/ui-audit.md` 长度 ≤ 80 行；模板：

```markdown
## 5. UI 审计

- 总分：72 / 100（verdictHint: caveat）
- 视口：375 / 768 / 1440
- 必修失败数：2

| Route | 375 | 768 | 1440 | must-Fail |
|------|-----|-----|------|----------|
| /todos | 60 | 70 | 70 | 2 |

### Top 3 必修问题

1. UI-STATE-09 深色模式（/todos）：声称支持但实际未实施…
2. ...

### 降级

- `vision-judge` 不可用：UI-STATE-09 视觉对比走 dom 启发式。
- `browser-control` 不可用：整 skill Blocked（如适用）。
```

---

## 判定与重试

| 现象 | 处置 |
|-----|------|
| 单次 `browser-control.goto` 超时（> 10s） | 该 route × viewport 全部条目落 `Blocked`，reason `goto-timeout`；不重试整个 skill |
| 截图全黑 / 全白 | 当前条目 `Blocked`，reason `blank-screenshot`；继续下一条；累计 ≥ 5 张 → 整 skill `Blocked`，reason `rendering-broken` |
| visual-judge 返回非 JSON / 越界 | 按 [prompts/visual-judge.md §7](../prompts/visual-judge.md) 处置；不重启 skill |
| login 流程失败 | "需登录"路由全部条目 `Blocked`，reason `auth-setup-failed`；公开路由继续 |
| `summary.mustFails ≥ 3` | `status=Fail`，不需要重试；交给 skill 07 让其进入 verdict |
| skill 整体异常（脚本崩溃） | 重试 1 次；仍失败 → `status=Blocked`，reason `internal-error`，把堆栈写入 `meta.errors[]` |

---

## 降级

### a. `browser-control` 不可用（整 skill Blocked）

- 写 `ui-audit.json = { status:"Blocked", reason:"capability-missing:browser-control", routes: [] }`。
- 报告 §5 模板填充："本次 run 未具备 browser-control 能力；UI 审计未执行。建议在 Codex / Claude Code / Cursor 等具备 Playwright 控制能力的宿主上回归。"
- 不影响其他 skill；功能测试 skill 04 中 browser 类 AC 已各自降级。

### b. `vision-judge` 不可用（部分降级）

- 仍执行整 skill，但所有"仅依赖视觉"的条目走各自 `fallback`：
  - UI-STATE-01：dom grep `Lorem ipsum | TODO | undefined`。
  - UI-STATE-06：`scrollWidth > clientWidth`。
  - UI-STATE-09：grep `dark:` 变体覆盖率。
  - A11Y-01：dom 计算 WCAG 对比度公式（取 `color` / `background-color`），低于 4.5:1 判 Fail。
  - 无 fallback 字段的 → `Blocked`，reason `capability-missing:vision-judge`。
- `meta.degradations` 追加 `vision-judge-missing`。

### c. `read-file` / `write-file` 不可用

- 应在 skill 00（能力自检）阶段被拦截；本 skill 不重复处理。

---

## 自测说明

- **正向回归**：在具备 `browser-control` 的宿主上对 `.qa-agent/examples/sample-todo-app/` 跑本 skill；M3.5 已埋设：
  - UI-BUG-A 深色模式断裂 → UI-STATE-09 在 4 个 route 全 Fail（命中率 100%）。
  - UI-BUG-B 焦点环消失 → A11Y-05 在 `/login` Fail。
  - UI-BUG-D 空态被移除 → UI-STATE-03 在 `/todos` Fail。
  - DoD：上述 3 类 ≥ 2 类命中即视为 skill 通过。
- **降级回归**：当前会话 `browser-control=false`；预期 `ui-audit.json = {status:"Blocked", reason:"capability-missing:browser-control"}`，且 §5 报告片段含降级说明（M3.8 已验证）。
- **冒烟产物核对**：每次 run 完毕检查 `screenshots/` 与 `dom/` 中文件数 ≥ `routes × viewports × 9` 的 70%（loading / RTL / i18n / dark 在 `NotApplicable` 时可缺）。
- **回归触发**：本文件、`ui-states-checklist.md`、`a11y-checklist.md`、`prompts/visual-judge.md` 任一改动。
