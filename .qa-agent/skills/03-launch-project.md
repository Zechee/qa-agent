# Skill 03: 启动项目（Launch Project）

> 状态：M2 完整版。本 skill 是 7 步流程的第三步，**唯一**产出 `launch.json`，并把进程 pid 写进 `state.json` 供 §finally 收尾。M2 阶段只覆盖本地 dev server 启动；容器编排、远程部署留 M4+。

---

## 目标

按 `profile.json` 的建议启动被测项目，等待就绪信号，确保 skill 04 有可用环境；测试结束后 **必须** kill 进程并清理隔离数据。

---

## 输入

1. `.qa-agent/run/<ts>/profile.json` —— skill 02 产物
2. `.qa-agent/run/<ts>/config.resolved.json` —— 覆盖启动命令 / readyUrl / readyTimeoutMs
3. `.qa-agent/run/<ts>/capabilities.json` —— 必须 `run-command=true`
4. 项目根的依赖清单（用于决定是否需要 install）

---

## 步骤

1. **能力前置检查**
   - `run-command=false` → 直接走 §降级"无 run-command"。
   - `profile.type=unknown` 或 `suggestedLaunch.command` 为空 → 走 §降级"画像不全"。
2. **包管理器与依赖**
   - 包管理器取 `profile.packageManager`；若 `node_modules/` 已存在且无 `--force-install`，默认**跳过 install**（M2 假设用户已 `npm install`）。
   - 若 `node_modules/` 缺失：**必须先向用户请求授权**（"是否允许执行 `<pm> install`？"）。未授权 → 写 `launch.json.stopped=true` + reason `install-not-authorized`，所有 web 类 AC 改 Blocked。
3. **隔离测试数据**（这一步**禁止跳过**）
   - 数据库文件、缓存目录、上传目录等，必须重定向到 `.qa-agent/run/<ts>/` 之下。
   - Next/Prisma + SQLite 项目的标准做法：通过环境变量覆盖 `DATABASE_URL=file:<abs path to .qa-agent/run/<ts>/test.db>`。
   - 端口：避免与开发者本机冲突，默认 `PORT=31xx`。**端口选择算法**：
     1. 首选 `3100`（保持跨 run 可复现，便于人肉 curl）。
     2. 启动前用 `lsof -iTCP:<port> -sTCP:LISTEN` 探测；若被占用则在 `[3100, 3199]` 区间内 +1 递增直到空闲。
     3. 若 3100-3199 全被占用 → 写 `launch.json.stopped=true` + reason `port-range-exhausted`，所有 web 类 AC 在 skill 04 改 Blocked。
     4. 配置覆盖：`config.project.launch.port` 显式给定时优先使用该值；占用则直接 Blocked，不再回退（避免改写用户契约）。
     把最终 port 写入 `launch.json.port`，并把对应 `readyUrl` 改写为 `http://localhost:<port>`。
   - 把上述变量合并到 `profile.suggestedLaunch.env` 后传给启动命令。
4. **启动**
   - 用 `run-command` 在隔离环境异步执行启动命令；记录 `pid`、`startedAt`。
   - `stdout`/`stderr` 串流到 `.qa-agent/run/<ts>/logs/launch.log`（追加模式，行首带 ISO 时间戳）。
5. **就绪探测**
   - 轮询 `readyUrl`，每 500ms 一次，最长 `config.project.launch.readyTimeoutMs`（默认 60000ms）。
   - 命中 2xx/3xx 视为就绪，记 `readyAt`、`healthcheck.statusCode`。
   - 优先用 `http-request`；缺则降级为 `run-command` + `curl -s -o /dev/null -w '%{http_code}' <url>`。
6. **失败处置**
   - 超时未就绪：
     1. 用 `run-command` 把最近 100 行 `launch.log` 复制到 `.qa-agent/run/<ts>/logs/launch-error.log`。
     2. kill 进程（`kill <pid>`；7 秒后仍存活则 `kill -9`）。
     3. 写 `launch.json.stopped=true` + `healthcheck.reason="ready-timeout"`。
     4. 所有 web 类 AC 在 skill 04 中改 Blocked，`reason=launch-failed`。
7. **回写状态**
   - `state.json` 追加：
     ```json
     {"skill": "03", "status": "ok", "pid": 12345, "port": 3100, "readyAt": "...", "logPath": "logs/launch.log"}
     ```
   - 同时把 `pid` 与 `port` 单独写到 `state.json.launch`，供 §finally 与 skill 04 引用。

### §finally（必须执行，无论 skill 04-07 成败）

- 由 skill 07 在写完最终报告后**显式触发**，或在宿主 Agent 接收到中断信号时触发。
- 步骤：
  1. 读 `state.json.launch.pid`；若进程仍存活，先 `kill`，7s 后 `kill -9`。
  2. 在 `state.json.launch` 追加 `{"stopped": true, "stoppedAt": "<iso>"}`。
  3. 不删 `test.db` —— 留作回归证据（用户可手动清理）。

---

## 工具要求

- **必需**：`read-file`、`write-file`、`run-command`
- **可选**：`http-request`（缺失时降级到 `curl`）

---

## 输出

| 文件 | 说明 | Schema 节点 |
|------|------|-----------|
| `.qa-agent/run/<ts>/launch.json` | 启动元数据（pid、port、readyAt、healthcheck） | `LaunchResult` |
| `.qa-agent/run/<ts>/logs/launch.log` | 串流 stdout/stderr | — |
| `.qa-agent/run/<ts>/logs/launch-error.log` | 失败时的最后 100 行 | — |
| `.qa-agent/run/<ts>/state.json` | 进度追加（含 launch.pid / port / stopped） | — |

`launch.json` 示例：

```json
{
  "pid": 54321,
  "port": 3100,
  "startedAt": "2026-05-22T16:05:00Z",
  "readyAt": "2026-05-22T16:05:03Z",
  "healthcheck": { "url": "http://localhost:3100", "statusCode": 200 },
  "logPath": "logs/launch.log",
  "stopped": false
}
```

---

## 判定与重试

| 校验项 | 通过条件 | 不通过的处置 |
|--------|---------|------------|
| 命令实际启动 | `run-command` 返回 pid，且 1 秒内未退出 | 立即 kill，写 `crash-on-start`；skill 04 全部 web AC 改 Blocked |
| readyUrl 2xx/3xx | 在 `readyTimeoutMs` 内命中 | 否则按 §6 处理 |
| 端口未冲突 | 选定 port 未被占用（按 §3 步骤 3 算法） | 冲突时按算法在 3100-3199 递增；区间耗尽 → blocked，reason `port-range-exhausted` |
| 数据隔离 | `DATABASE_URL` 或等价变量指向 `.qa-agent/run/<ts>/`（满足 `data-isolation` 能力契约，见 AGENTS.md §3） | 未隔离 → 拒绝启动，blocked，reason `isolation-missing` |

重试策略：仅"端口冲突"自动重试；其他失败一律走降级，不重试。

---

## 降级

- **无 `run-command`**：直接写 `launch.json.stopped=true` + `reason="capability-missing:run-command"`，所有 web 类 AC 在 skill 04 改 Blocked。
- **画像不全**（`type=unknown` 或命令为空）：写 `reason="profile-incomplete"`，提示用户在 `qa-agent.config.yaml` 显式指定 `project.launch.command` 与 `readyUrl`。
- **缺 `http-request`**：用 `curl` 探测；若连 `curl` 也不可用，把 readyTimeout 缩短到 10s 并改为"启动 10s 内进程未崩溃即视为就绪（弱判定）"，并在 `healthcheck.reason` 标 `weak-readiness`。
- **install 未授权**：见 §步骤 2。
