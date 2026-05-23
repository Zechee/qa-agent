# Skill 02: 项目画像（Profile Project）

> 状态：M2 完整版。本 skill 是 7 步流程的第二步，**唯一**产出 `profile.json`，决定 skill 03/04 走 web / API / CLI / library 哪条分支。M2 阶段只要求 `web-fullstack` 分支可用，其他类型可写出 `type` 与建议但允许后续 skill 退化为 Blocked。

---

## 目标

通过扫描项目根的依赖清单、配置文件与入口目录，识别项目类型与启动方式，写入 `.qa-agent/run/<ts>/profile.json`，供 [skills/03-launch-project.md](./03-launch-project.md) 与 [skills/04-functional-testing.md](./04-functional-testing.md) 引用。

---

## 输入

1. `.qa-agent/run/<ts>/config.resolved.json` —— 若 `project.type` 已显式声明，直接采纳并跳到 §步骤 5（仍要补全 framework / packageManager / routes 等推断字段）。
2. 项目根的以下文件（按检测顺序）：
   - `package.json`（含 `dependencies` / `devDependencies` / `scripts`）
   - `pnpm-lock.yaml` / `yarn.lock` / `package-lock.json` / `bun.lockb`
   - `pyproject.toml` / `requirements.txt`
   - `pom.xml` / `build.gradle`
   - `go.mod`
   - `Cargo.toml`
   - `Dockerfile` / `docker-compose.yml`（辅助识别）
3. 入口与路由目录：`app/`、`src/app/`、`pages/`、`src/pages/`、`routes/`、`src/routes/`、`api/`、`src/api/`、`cmd/`、`bin/`。

---

## 步骤

1. **加载配置**
   - 读取 `config.resolved.json`；若 `project.type` 已被用户声明，跳到 §5。
2. **识别包管理器**
   - 命中规则（出现第一个即采纳）：
     - `pnpm-lock.yaml` → `pnpm`
     - `yarn.lock` → `yarn`
     - `bun.lockb` → `bun`
     - `package-lock.json` 或仅 `package.json` → `npm`
     - `pyproject.toml` 中含 `[tool.poetry]` → `poetry`，否则 `pip`
     - `pom.xml` → `maven`；`build.gradle*` → `gradle`
     - `go.mod` → `go`
     - `Cargo.toml` → `cargo`
   - 命中后写入 `packageManager`。
3. **识别项目类型**
   - 优先级判定（命中第一条即采纳，并把判定证据写入 `reasons[]`）：
     | type | 判定条件 |
     |------|---------|
     | `web-fullstack` | `package.json` 含 `next` 或 `nuxt` 或 `remix` **且** 存在 `app/api/`、`pages/api/`、`src/app/api/`、`src/pages/api/` 至少一个目录 |
     | `web-frontend` | 含 `next` / `nuxt` / `remix` / `vite` / `react-scripts` 但未发现服务端路由目录 |
     | `web-backend` | 含 `express` / `fastify` / `koa` / `hapi` / `nestjs` 或 `pyproject` 含 `fastapi` / `flask` / `django`，且无前端框架 |
     | `api` | `package.json` 仅有 `express` / `fastify` / `koa` 且无 `react` / `vue`，或 `openapi.yaml` 存在 |
     | `cli` | `package.json` 含 `bin` 字段；或 `pyproject` 含 `[project.scripts]`；或 `cmd/` 目录 |
     | `library` | `package.json` 含 `main`/`exports` 且无入口路由；或 Cargo / Maven 产物为 lib |
     | `unknown` | 以上全部不命中 |
4. **推断启动命令与就绪 URL**（仅 web-* 类型）
   - 启动命令优先级：`config.project.launch.command` > `scripts.dev` > `scripts.start` > 框架默认（`next dev`、`vite`、`nest start --watch`）。
   - 就绪 URL：`config.project.launch.readyUrl` > 框架默认 `http://localhost:3000`（next/nuxt）、`http://localhost:5173`（vite）。
   - 把建议写入 `suggestedLaunch`、`suggestedReadyUrl`（**不**真正执行，启动由 skill 03 负责）。
5. **采集路由清单**（仅 web-fullstack / web-frontend / web-backend）
   - 递归遍历 `src/app/api/**/route.{ts,js}`、`src/app/**/page.{ts,tsx,js,jsx}`、`pages/api/**`、`routes/**`，把相对路径转换为 URL path（如 `src/app/api/auth/login/route.ts` → `/api/auth/login`）。
   - 同时记录 HTTP 方法：解析文件内导出的 `GET|POST|PUT|PATCH|DELETE|OPTIONS` 标识符（用 `read-file` + 简单正则，不依赖 TS 编译）。
   - 结果写入 `detectedRoutes[]`，每项 `{ "path": "...", "methods": ["GET","POST"], "file": "..." }`。
6. **写入产物**
   - 输出 `.qa-agent/run/<ts>/profile.json`，结构必须通过 [templates/qa-report.schema.json](../templates/qa-report.schema.json) `Profile` 节点校验。
7. **回写状态**
   - 在 `.qa-agent/run/<ts>/state.json` 追加：
     ```json
     {"skill": "02", "status": "ok", "type": "<...>", "routes": N}
     ```

---

## 工具要求

- **必需**：`read-file`、`write-file`
- **可选**：无（不需要启动项目或联网）

---

## 输出

| 文件 | 说明 | Schema 节点 |
|------|------|-----------|
| `.qa-agent/run/<ts>/profile.json` | 项目类型 + 启动建议 + 路由清单 | `Profile` |
| `.qa-agent/run/<ts>/state.json` | 进度追加 | — |

`profile.json` 示例：

```json
{
  "type": "web-fullstack",
  "framework": "next@14",
  "packageManager": "npm",
  "suggestedLaunch": {
    "command": "npm run dev",
    "env": { "DATABASE_URL": "file:.qa-agent/run/<ts>/test.db" },
    "port": 3100
  },
  "suggestedReadyUrl": "http://localhost:3100",
  "detectedRoutes": [
    { "path": "/api/auth/signup", "methods": ["POST"], "file": "src/app/api/auth/signup/route.ts" },
    { "path": "/api/todos", "methods": ["GET", "POST"], "file": "src/app/api/todos/route.ts" }
  ],
  "reasons": [
    "package.json 含 next@14",
    "存在 src/app/api/ 目录 → fullstack"
  ]
}
```

---

## 判定与重试

| 校验项 | 通过条件 | 不通过的处置 |
|--------|---------|------------|
| `type` 落在枚举内 | `web-fullstack` / `web-frontend` / `web-backend` / `api` / `cli` / `library` / `unknown` 之一 | 不通过则强制改 `unknown` 并写 reason |
| `packageManager` 非空（web-* 类型） | 至少识别出一种 | 不通过 → 默认 `npm` 并 warn |
| `suggestedLaunch.command` 非空（web-* 类型） | 命中 scripts.dev / scripts.start / 框架默认 | 不通过 → 写空字符串 + reason `launch-unknown`，由 skill 03 决定是否 Blocked |
| `detectedRoutes` 非空（fullstack/backend） | 至少识别出 1 条 | 不通过 → reason `no-routes-detected`，不阻塞但提示 skill 04 的 http 类 AC 可能要降级 |

不重试：profile 只是建议，错误识别由 skill 03 的启动失败兜底。

---

## 降级

- **`type=unknown`**：保留 reason，写出 `suggestedLaunch.command=""`；skill 03 读到 unknown 时立即写 blocked，所有 web 类 AC 改 Blocked。
- **缺少 `package.json` 等清单**：把扫描到的可疑入口文件路径放进 `reasons[]`，提示用户在 `qa-agent.config.yaml` 显式设 `project.type` 与 `project.launch.command`。
- **多框架并存**（如同时有 next + express）：按 §3 优先级表第一条命中，把其他命中放入 `reasons[]`，由用户在配置里覆盖。

---

## 附录 A：M4 扩展（api / cli / library 分支补全）

> 本节在 §3 的"识别项目类型"判定表基础上补全 api / cli / library 三种类型的**采集与建议字段**；skill 04 在附录 B 中各自有独立执行 lane。

### A.1 `type = api`

- **进一步采集**：
  - `detectedRoutes[]`：从 `routes/` / `src/routes/` / `app.js` / `server.js` 解析 Express/Fastify 的 `app.METHOD('/path', handler)` 调用；登记 `{ path, methods[], file, line }`，并把 handler 上方 / 内部出现的 `auth` / `requireAuth` / `passport.authenticate` 等中间件名记入 `requiresAuth=true/false`（启发式）。
  - `suggestedLaunch.command`：`scripts.start` > `node <main>` > `scripts.dev`。
  - `suggestedReadyUrl`：默认 `http://localhost:3000`（可被 `PORT` env 覆盖）。
- **healthcheck**：若 `detectedRoutes[]` 含 `GET /health`、`/healthz`、`/api/health`、`/` 任一，取第一条作为 `healthcheck.url`；否则取首个 GET 路由。

### A.2 `type = cli`

- **进一步采集**：
  - `cliBin`：`package.json.bin` 字段（字符串 → `{ "<pkgName>": <path> }`；对象 → 原样保留）；选 first key 作为 `primaryBin`。
  - `cliSubcommands[]`：以 `node <primaryBin> --help` 为参考，但**不**在本 skill 真实执行；只把 `<primaryBin>` 文件中的 `commander.command('xxx')` / `yargs.command('xxx')` / `process.argv[2]==='xxx'` 字符串字面量提取到 `cliSubcommands[]`。
  - `suggestedLaunch.command`：CLI 不需要常驻进程；本字段写 `""`，并把 `cliBin` / `cliSubcommands` 标在 `notes`。
- skill 03 见到 `type=cli` 直接写 `launch.json = { skipped: true, reason: "cli-no-server" }`，不真正启动。

### A.3 `type = library`

- **进一步采集**：
  - `libraryEntry`：`package.json.exports`（推荐） > `module` > `main`；解析为 ESM/CJS 双形态时各记一条。
  - `publicApis[]`：用 `read-file` 读取 `libraryEntry` 指向的入口文件，正则提取 `export function` / `export const` / `export class` 名称；条件：导出名首字符非下划线。
  - `suggestedLaunch.command`：写 `""`，由 skill 03 直接 skip。
- skill 03 见到 `type=library` 写 `launch.json = { skipped: true, reason: "library-no-server" }`。

### A.4 `productType` 与 skill 05/06 的对齐

- `productType` 直接复用 `type`；skill 05（UI 审计）与 skill 06（AI 味）见到 `api / cli / library` 走各自的 `NotApplicable` 分支，不必复制本附录。

