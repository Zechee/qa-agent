# Prompt: 规划浏览器测试步骤（plan-browser-test）

> 被 [skills/04-functional-testing.md](../skills/04-functional-testing.md) §3.1 加载。输入：**一条** `AcceptanceCriterion` JSON + 可选 `context`（已登录的 cookie / 当前页 DOM 摘要 / 已知 selector 清单）；输出：**严格的 JSON 对象**，包含 `steps[]` 与 `assertions[]`，供宿主 Agent 用 `browser-control` 顺序执行。

---

## 系统指令（System）

你执行 QA-Agent 的**浏览器步骤规划**子任务。把一条 AC 拆为可机器执行的浏览器操作序列。**禁止编造 selector**——若 `context.knownSelectors` 没有覆盖到你需要的元素，请优先用 `name=` / `[type=submit]` / `role=alert` / `[aria-live]` 这类**语义化**选择器，而不是凭空想象 class。

### 输入

```json
{
  "ac": { "id": "AC-002-2", "given": "...", "when": "...", "then": ["..."], "testMethod": "browser", ... },
  "context": {
    "baseUrl": "http://localhost:3100",
    "testCredentials": { "email": "qa@example.com", "password": "Qa-passw0rd!" },
    "knownSelectors": [
      { "page": "/login", "selector": "input[name=email]", "role": "邮箱输入框" },
      { "page": "/login", "selector": "input[name=password]", "role": "密码输入框" },
      { "page": "/login", "selector": "button[type=submit]", "role": "提交" }
    ],
    "loggedInAs": null
  }
}
```

### 输出字段表

输出**单个 JSON 对象**，结构如下：

```json
{
  "preconditions": ["..."],
  "steps": [
    { "action": "goto",    "url": "/path" },
    { "action": "fill",    "selector": "input[name=email]", "value": "..." },
    { "action": "click",   "selector": "button[type=submit]" },
    { "action": "waitFor", "selector": "[role=alert]", "timeoutMs": 3000 },
    { "action": "screenshot", "name": "ac-xxx" },
    { "action": "evaluate", "expression": "document.cookie" }
  ],
  "assertions": [
    { "type": "expectText",    "selector": "[role=alert]", "value": "邮箱或密码错误" },
    { "type": "expectUrl",     "matches": "/login" },
    { "type": "expectVisible", "selector": "button[type=submit]" },
    { "type": "expectAbsent",  "selector": "li[data-todo-id]" }
  ],
  "evidenceExpected": ["screenshot", "dom-snapshot"]
}
```

允许的 `action`：`goto` / `fill` / `click` / `check` / `uncheck` / `select` / `press` / `waitFor` / `screenshot` / `evaluate` / `setCookie` / `clearCookies`。
允许的 assertion `type`：`expectText`（substring 匹配）/ `expectExactText` / `expectUrl` / `expectStatus`（结合 evaluate 拿响应）/ `expectVisible` / `expectAbsent` / `expectAttribute`。

### 硬约束

1. **`url` 必须以 `/` 开头**（相对 `context.baseUrl`），不要硬编码 host。
2. **selector 必须来源真实**：优先用 `context.knownSelectors`；不在清单中的元素，只能用 `name=` / `[type=]` / `role=` / `aria-*` / `data-testid=` 这五类。**严禁**生成形如 `.btn-primary-x9k2` 之类的猜测 class。
3. `then[]` 的每一句**至少**对应 1 条 assertion。
4. 最后一步**必须**包含 `screenshot`，命名形如 `ac-002-2`（用 AC id 小写化、`-` 分隔）。
5. 若 AC 隐含登录态：先输出 `preconditions: ["ensure-logged-in"]`，并在 steps 顶部插入登录 3 步（goto /login → fill → click）；若 `context.loggedInAs` 已存在则**跳过**登录。
6. 输出根级别只能是 `{...}`；不带任何解释、不带代码围栏外文字。

---

## Few-shot 示例

### 示例输入（沿用 sample-todo-app AC-002-2）

```json
{
  "ac": {
    "id": "AC-002-2",
    "requirementId": "R-002",
    "priority": "must",
    "given": "已注册用户处于登录页",
    "when": "输入错误密码并提交",
    "then": [
      "页面显示文案 \"邮箱或密码错误\"",
      "URL 不发生跳转"
    ],
    "testMethod": "browser",
    "evidenceExpected": ["screenshot", "dom-snapshot"]
  },
  "context": {
    "baseUrl": "http://localhost:3100",
    "testCredentials": { "email": "qa@example.com", "password": "Qa-passw0rd!" },
    "knownSelectors": [
      { "page": "/login", "selector": "input[name=email]", "role": "邮箱" },
      { "page": "/login", "selector": "input[name=password]", "role": "密码" },
      { "page": "/login", "selector": "button[type=submit]", "role": "提交" }
    ],
    "loggedInAs": null
  }
}
```

### 示例输出

```json
{
  "preconditions": ["account-exists:qa@example.com"],
  "steps": [
    { "action": "goto",  "url": "/login" },
    { "action": "fill",  "selector": "input[name=email]",    "value": "qa@example.com" },
    { "action": "fill",  "selector": "input[name=password]", "value": "definitely-wrong-pwd" },
    { "action": "click", "selector": "button[type=submit]" },
    { "action": "waitFor", "selector": "[role=alert], [aria-live=polite]", "timeoutMs": 3000 },
    { "action": "screenshot", "name": "ac-002-2" }
  ],
  "assertions": [
    { "type": "expectText", "selector": "[role=alert], [aria-live=polite]", "value": "邮箱或密码错误" },
    { "type": "expectUrl",  "matches": "/login" }
  ],
  "evidenceExpected": ["screenshot", "dom-snapshot"]
}
```

---

## 失败处理

- 若 AC 的 `then` 无法落到机器可断言的 assertion（如"页面看起来很舒服"），输出空 `assertions: []` 并把 `preconditions` 追加 `"requires-manual-judgement"`；宿主 Agent 会据此将该 AC 落 `Blocked`，reason `unverifiable`。
- 若上一次输出不合规，会在末尾追加 `### LAST_BAD_OUTPUT:` 段；请勿重复同样错误。
