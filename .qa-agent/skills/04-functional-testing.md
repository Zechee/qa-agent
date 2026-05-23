# Skill 04: 功能测试（Functional Testing）

> 状态：M2 完整版（仅覆盖 `web-fullstack` 分支；`web-frontend` / `web-backend` 走同一套；API / CLI / Library 分支留 M4）。本 skill 是 7 步流程的第四步，把 `ac-list.json` 中的每条 AC 翻译为可执行操作并产出 `AcResult`。

---

## 目标

对 `ac-list.json` 的每条 AC，按 `testMethod` 分流执行，收集证据，输出独立的 `results/<acId>.json`（结构 = `AcResult`），并把全量摘要追加到 `state.json`。**所有结论必须以证据为根**——无证据 → Blocked。

---

## 输入

1. `.qa-agent/run/<ts>/ac-list.json` —— skill 01 产物
2. `.qa-agent/run/<ts>/profile.json` —— skill 02 产物（取 `detectedRoutes`、`port`）
3. `.qa-agent/run/<ts>/launch.json` —— skill 03 产物（取 `port`、`stopped`）
4. `.qa-agent/run/<ts>/capabilities.json` —— 决定哪些 testMethod 可执行
5. `.qa-agent/run/<ts>/config.resolved.json` —— 取 `testCredentials`、`skip` 通配符、是否允许破坏性测试
6. [checklists/acceptance-categories.md](../checklists/acceptance-categories.md) —— 维度对照清单
7. [prompts/plan-browser-test.md](../prompts/plan-browser-test.md) —— browser 类 AC 的步骤生成 prompt

---

## 步骤

1. **前置检查**
   - `launch.json.stopped=true` 或缺失 → 全部 web 类 AC 标 Blocked，reason `launch-failed`，直接进入 §写入产物。
   - 加载 `config.skip[]` 通配符（如 `AC-007-*`）；命中的 AC 直接写 `status=Skipped`，reason `user-skipped`。
2. **AC 分流**
   - 遍历 `ac-list.json.items`，按 `testMethod` 分桶：
     | testMethod | 处理路径 | M2 是否实现 |
     |-----------|---------|----------|
     | `browser` | §3.1 浏览器路径 | ✅ |
     | `http` | §3.2 HTTP 路径 | ✅ |
     | `static` | §3.3 静态扫描路径 | ✅ |
     | `cli` | — | ❌（M4），M2 标 Skipped，reason `not-implemented-m2` |
     | `manual` | — | ❌，M2 标 Skipped，reason `manual-not-supported` |

### §3.1 browser 路径

1. 检查 `capabilities.browser-control`；缺失 → §降级 a。
2. 把当前 AC（含 `given/when/then`）和已知前置探测信息（如已登录的测试账号 cookie、当前页 DOM 摘要）一并喂给 [prompts/plan-browser-test.md](../prompts/plan-browser-test.md)，让宿主 Agent 的 LLM 输出 **`steps[]` + `assertions[]`** 的 JSON。
3. 用 `browser-control` 顺序执行 steps：`goto` / `fill` / `click` / `waitFor` / `screenshot` / `evaluate`。
4. 每步执行后：
   - 错误（selector 找不到、超时）→ 立刻 `screenshot`，把错误写入 `actual`，本条 AC 落 `Fail` 或 `Blocked`（区分见 §判定）。
5. 执行 assertions：`expectText` / `expectUrl` / `expectStatus` / `expectVisible`。任一失败 → `Fail`。
6. 强制产物（**仅当 `capabilities.browser-control=true`**）：
   - 截图存 `.qa-agent/run/<ts>/screenshots/<acId>.png`
   - DOM 快照（`page.content()`）存 `.qa-agent/run/<ts>/dom/<acId>.html`
   - 浏览器控制台日志摘录存 `.qa-agent/run/<ts>/dom/<acId>.console.log`
   - 走 §降级 a 的 degraded 路径时，本步产物用 `results/<acId>.http.raw` + `results/<acId>.static.txt` + 可选 `dom/<acId>.html` 替代；§判定 "Pass/Fail 证据完整" 的校验在 degraded 路径不要求截图存在。

### §3.2 http 路径

1. 检查 `capabilities.http-request`；缺失 → 用 `run-command` + `curl -i` 替代。
2. 根据 AC 描述构造请求（method、url、headers、body）；登录态请求必须先调用 `POST /api/auth/login` 获取 `Set-Cookie` 并复用。
3. 发送请求，把以下落到 `.qa-agent/run/<ts>/results/<acId>.http.json`：
   ```json
   {
     "request": { "method": "POST", "url": "...", "headers": {}, "body": "..." },
     "response": { "status": 200, "headers": {}, "bodyText": "..." },
     "durationMs": 42
   }
   ```
4. 断言：按 AC 的 `then[]` 转化为 status / header / body 子串检查。
5. **安全闸门**：禁止对 `config.skip` 之外的破坏性接口发起请求；禁止访问外部域名（除非 `audit.allowExternal=true`）。

### §3.3 static 路径

1. 读取 AC `notes` 或 `then[]` 中提及的扫描模式（如"包含 bcrypt"、"无 createHash"）。
2. 用 `read-file` 拉取目标路径，正则匹配（`grep` 风格），输出命中行号到 `.qa-agent/run/<ts>/results/<acId>.static.json`：
   ```json
   {
     "pattern": "bcrypt|argon2",
     "scope": ["src/lib/**/*.ts"],
     "matches": [{ "file": "src/lib/password.ts", "line": 3, "snippet": "..." }],
     "negativeMatches": [{ "pattern": "createHash\\('sha256'\\)", "file": "src/lib/password.ts", "line": 3 }]
   }
   ```
3. 断言：根据 AC 的"应找到 / 应不出现"判定 Pass / Fail。

4. **每条 AC 写出 `AcResult`**

   把上述桶产物总结为单文件 `.qa-agent/run/<ts>/results/<acId>.json`：

   ```json
   {
     "acId": "AC-002-2",
     "status": "Fail",
     "expected": "登录失败时页面显示 \"邮箱或密码错误\"",
     "actual": "页面仅显示 \"登录失败，请重试。\"，缺少需求文案",
     "reproSteps": [
       "1. 访问 /login",
       "2. 邮箱填 qa@example.com，密码填 wrongpass",
       "3. 点击登录按钮"
     ],
     "evidence": [
       { "kind": "screenshot", "path": "screenshots/AC-002-2.png" },
       { "kind": "dom-snapshot", "path": "dom/AC-002-2.html" }
     ],
     "relatedFiles": [
       { "file": "src/app/login/page.tsx", "locator": "L40-L48" }
     ],
     "suggestion": "在 401 分支把错误文案改为 \"邮箱或密码错误\"，并保留 role=alert 容器。",
     "severity": "High",
     "reason": null
   }
   ```

5. **生成全量摘要**

   写 `.qa-agent/run/<ts>/results/_summary.json`：
   ```json
   {
     "counts": { "pass": 8, "fail": 5, "blocked": 2, "skipped": 5, "notTested": 0 },
     "mustAllPassed": false,
     "failures": ["AC-001-2", "AC-002-2", "AC-003-4", "AC-004-2", "AC-009-1"],
     "degradedBrowserAcs": ["AC-001-1", "AC-002-2"]
   }
   ```

6. **回写状态**
   - `state.json` 追加：
     ```json
     {"skill": "04", "status": "ok", "counts": {}, "failures": []}
     ```

---

## 工具要求

- **必需**：`read-file`、`write-file`、`run-command`
- **可选**：`browser-control`（缺失 → browser AC 降级或 Blocked）、`http-request`（缺失 → curl 替代）

---

## 输出

| 文件 | 说明 | Schema 节点 |
|------|------|-----------|
| `.qa-agent/run/<ts>/results/<acId>.json` | 单条 AC 结果 | `AcResult` |
| `.qa-agent/run/<ts>/results/<acId>.http.json` | http 路径裸响应 | — |
| `.qa-agent/run/<ts>/results/<acId>.static.json` | static 路径命中详情 | — |
| `.qa-agent/run/<ts>/results/_summary.json` | 全量计数与失败 id | `RunSummary` |
| `.qa-agent/run/<ts>/screenshots/<acId>.png` | browser 截图 | — |
| `.qa-agent/run/<ts>/dom/<acId>.html` | DOM 快照 | — |

---

## 判定与重试

### 静态证据上限规则（v1.1 强制）

**browser 类 AC 在仅有 static 证据时，最高只能落 `NeedsConfirmation`，不得直接 `Fail`。**

| AC 原 testMethod | 实际执行通道 | 允许的最高严重度 |
|------------------|-------------|------------------|
| `browser` | browser 真跑 + 截图 | `Fail`（任意 severity） |
| `browser` | http 替代（status/body 断言成立） | `Fail`（任意 severity） |
| `browser` | **仅 static**（grep / AST 命中） | **`NeedsConfirmation`**（不计入 must Fail；写入 `_summary.needsConfirmation[]`） |
| `static` | static | `Fail`（任意 severity） |
| `http` | http 真发请求 | `Fail`（任意 severity） |

理由：静态命中（如"`<Link href="/reading">` 存在"）可能被运行时 feature flag、middleware、route guard 屏蔽；未真跑前盖 `Fail must` 会产生假阳性、毁掉报告可信度。

**`status` 取值扩展为**：`{Pass, Fail, Blocked, Skipped, NeedsConfirmation}`。`NeedsConfirmation` 在 `_summary.mustAllPassed` 计算中**不算 Fail**，但必须在 §修复建议中显式列出"需在有 browser-control 的宿主复跑"。

### 通用校验

| 校验项 | 通过条件 | 不通过的处置 |
|--------|---------|------------|
| `status` 取值 | ∈ `{Pass, Fail, Blocked, Skipped, NeedsConfirmation}` | 不合规自动改 `Blocked`，reason `invalid-status` |
| Fail 证据完整 | `reproSteps.length ≥ 1` **且** `evidence.length ≥ 1` **且** `suggestion` 非空 **且** 至少 1 项 evidence 是运行时证据（截图 / http 响应） | 缺一项 → 降为 `NeedsConfirmation`（browser 类）或 `Blocked`（其他类），reason `evidence-incomplete-or-static-only` |
| Pass 证据完整 | 至少 1 项 `evidence`（截图 / 响应 / 静态命中） | 否则降为 `Blocked`，reason `evidence-missing` |
| selector 真实性 | browser 路径的 selector 必须从前置探测 DOM 中提取 | LLM 编造 → 步骤执行失败，AC 直接 `Blocked`，reason `selector-not-found` |
| 重试次数 | 单条 AC 失败最多重跑 1 次（仅 browser 路径，针对 `network-timeout` / `stale-element`） | 第二次仍失败 → 按真实结果落库，不再重试 |

---

## 安全闸门

1. **禁止破坏性接口**：除非 `config.allowDestructive=true`，否则不得调用：删除全部数据、清空表、调用支付 / 发邮件 / 发短信、向外部域名 POST。命中时该 AC 落 `Skipped`，reason `destructive-not-authorized`。
2. **测试账号唯一来源**：仅使用 `config.testCredentials`；禁止读取项目自带的 `.env.production` 或调用真实凭据。
3. **数据隔离再次校验**：执行任何写请求前，再读一次 `launch.json.healthcheck.url`，确保 port 与 skill 03 启动的隔离实例一致；端口不一致立刻中止，全部写类 AC 落 Blocked。

---

## 降级

- **a) `browser-control` 缺失**：
  - 对每条 browser AC，尝试拆解为"http + static"组合（如 `AC-002-2` 登录失败文案 → http 命中 401 + static 扫描 `src/app/login/**` 是否存在文案）。
  - 若任一替代路径成立且断言可执行 → 用替代路径产生 `AcResult`，并在 `notes` 标 `degraded-from-browser`；最终 `status` 仍按断言结果落 `Pass/Fail/Blocked`（与 browser 路径同等计入 `_summary.counts`）。
  - 否则该 AC 落 `Blocked`，reason `capability-missing:browser-control`。
  - **统计要求**：所有走 degraded 路径的 AC（无论最终 Pass/Fail/Blocked）必须在 `_summary.degradedBrowserAcs[]` 中列出其 acId，便于报告 §9 "截断 / 降级" 小节自动回溯。`_summary.json` 因此新增字段：
    ```json
    { "degradedBrowserAcs": ["AC-001-1", "AC-002-2", "..."] }
    ```
- **b) `http-request` 缺失**：用 `run-command` + `curl -i` 替代，结果格式不变。
- **c) `run-command` 也缺失**：仅 static 路径可用；其余全部 Blocked，reason `capability-missing:run-command`。
- **d) 大量超时**：连续 3 条 AC 触发 `network-timeout` → 怀疑被测进程崩溃，立刻读 `launch.json.healthcheck.url`，崩溃则后续全部 AC 标 Blocked，reason `app-crashed-mid-run`，并把异常时间点写入 `state.json`。

---

## 附录 B：M4 扩展（api / cli / library 执行 lane）

> 本节补全 §3 的 `testMethod` 分流：把 `api` / `cli` / `library` 类型的 AC 从 M2 的 "Skipped:not-implemented-m2" 升级为实际可执行 lane。每条 AC 必须由 [skills/01-understand-requirements.md](./01-understand-requirements.md) 在生成时显式声明 `testMethod ∈ {http, cli, library}`；本 skill 不再二次推断。

### B.1 `testMethod=http`（已实现，沿用 §3.2；本节仅补 api 类型专有规则）

- **`type=api`** 项目的 http AC：
  - 鉴权策略由 `profile.json.detectedRoutes[].requiresAuth` 决定；若为 `true`，先调用 `config.testCredentials.auth` 中声明的获取 token 端点（如 `POST /api/auth/login`），把响应 token / cookie 注入后续请求 header。
  - 若 AC `notes` 含 `"unauthenticated"`，跳过认证步骤，直接发请求并断言 401/403。
- 产物路径与 web-fullstack 一致：`results/<acId>.http.json` + `results/<acId>.json`。

### B.2 `testMethod=cli`（M4 新增）

1. 检查 `capabilities.run-command`；缺失 → AC `Blocked`，reason `capability-missing:run-command`。
2. 从 AC `given/when/then` 抽取 invocation：
   - `when` 文本格式约定：`run \`<cmd>\``，例如 `run \`./bin/todo add "买菜"\``。
   - 没有命中模板 → 调 [prompts/plan-browser-test.md](../prompts/plan-browser-test.md) 的 cli 子节（M4 起追加），让 LLM 生成 `command` / `args[]` / `stdin?` 三段式 JSON。
3. 用 `run-command` 执行；产物：
   ```json
   // results/<acId>.cli.json
   {
     "command": "node",
     "args": ["bin/todo.js", "add", "买菜"],
     "stdin": null,
     "exitCode": 0,
     "stdoutPath": "results/<acId>.stdout.txt",
     "stderrPath": "results/<acId>.stderr.txt",
     "durationMs": 120
   }
   ```
4. 断言（按 AC `then[]`）：
   - `expectExitCode: 0` / `expectExitCodeNonZero: true`
   - `expectStdoutMatch: <regex>`
   - `expectStderrMatch: <regex>`
   - `expectFileExists: <path>`
5. **安全闸门**：禁止 `rm`/`mv` 等破坏性命令出现在 `args[]`，除非 `config.allowDestructive=true`；CLI 工作目录强制锁定在 `.qa-agent/run/<ts>/cli-sandbox/`，由 skill 03 在 launch 阶段创建。
6. 生成 `AcResult`：`evidence[]` 至少含 `{kind:"cli-stdout", path:".../<acId>.stdout.txt"}`。

### B.3 `testMethod=library`（M4 新增）

1. 检查 `capabilities.run-command`；缺失 → AC `Blocked`。
2. 生成临时驱动脚本到 `.qa-agent/run/<ts>/library-driver/<acId>.mjs`（或 `.py`）：
   ```js
   // 示例 driver
   import { divide } from "../../examples/sample-library/src/index.js";
   const got = divide(10, 0);
   process.stdout.write(JSON.stringify({ got }));
   ```
   driver 内容由 [prompts/plan-browser-test.md](../prompts/plan-browser-test.md) 的 library 子节（M4 起追加）按 AC `given/when/then` 生成。
3. 用 `run-command` 执行 driver；捕获 stdout JSON、stderr、exitCode。
4. 断言：
   - `expectReturn: <JSON value>` —— 与 driver stdout JSON 的 `got` 字段比对。
   - `expectThrows: true` + `expectErrorMessageMatch: <regex>` —— 期望抛错时检查 stderr。
5. **沙箱**：driver 严格只 import 库自身入口；禁止 `require('child_process')` 等。检测到禁用 import 立即 Blocked，reason `library-driver-unsafe`。
6. 产物：`results/<acId>.library.json` + `<acId>.json`。

### B.4 三种 lane 与 §3 表格对齐（M4 起）

| testMethod | 处理路径 | M2 状态 | M4 状态 |
|-----------|---------|--------|--------|
| `browser` | §3.1 | ✅ | ✅ |
| `http`    | §3.2 + B.1 | ✅ | ✅（补 api 鉴权策略） |
| `static`  | §3.3 | ✅ | ✅ |
| `cli`     | B.2 | ❌（Skipped） | ✅ |
| `library` | B.3 | ❌（Skipped） | ✅ |
| `manual`  | — | ❌ | ❌（永不实现，由 skill 07 在报告里列出"需人工"） |

