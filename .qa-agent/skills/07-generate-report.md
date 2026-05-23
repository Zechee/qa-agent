# Skill 07: 生成报告（Generate Report）

> 状态：M1 完整版 + M2 增量。本 skill 是 7 步流程的最后一步，把 `.qa-agent/run/<ts>/` 下所有中间 JSON 汇总为人类可读的 `qa-report.md`。运行模式（M1/M2/M3）的语义由 [AGENTS.md §1.1](../AGENTS.md#11-运行模式run-modes) 集中定义；本 skill 仅负责检测与渲染。

---

## 目标

读取本次运行目录下的全部中间产物，按 [templates/qa-report.md](../templates/qa-report.md) 填充占位符，校验完整性，写出最终报告到 `reportPath`（默认项目根 `qa-report.md`），并复制一份到 `.qa-agent/run/<ts>/qa-report.md`。

---

## 输入

| 文件 | M1 是否必需 | 说明 |
|------|----------|------|
| `.qa-agent/run/<ts>/config.resolved.json` | ✅ | 读取 `reportPath`、项目元信息 |
| `.qa-agent/run/<ts>/capabilities.json` | ✅ | 用于"能力声明"小节 |
| `.qa-agent/run/<ts>/requirements.json` | ✅ | 来自 skill 01 |
| `.qa-agent/run/<ts>/ac-list.json` | ✅ | 来自 skill 01 |
| `.qa-agent/run/<ts>/profile.json` | 可选 | M2 起由 skill 02 写入 |
| `.qa-agent/run/<ts>/results/*.json` | 可选 | M2 起由 skill 04 写入 |
| `.qa-agent/run/<ts>/ui-audit.json` | 可选 | M3 起由 skill 05 写入 |
| `.qa-agent/run/<ts>/ai-taste.json` | 可选 | M3 起由 skill 06 写入 |

---

## 步骤

1. **检测运行模式**
   - 优先读 `config.resolved.json.mode` 与 `config.resolved.skipSkills`；未显式给定时扫描 `.qa-agent/run/<ts>/` 实际存在的文件推断：
     - 仅 `requirements.json` + `ac-list.json` → `M1`
     - 含 `results/` 但无 `ui-audit.json` / `ai-taste.json` → `M2`
     - 三者齐备 → `M3`
   - 定义与报告渲染规则**严格以 [AGENTS.md §1.1 运行模式](../AGENTS.md#11-运行模式run-modes) 为准**，本 skill 不重复定义。
   - M1 模式下所有 AC 的 `status` 强制写为 `Not Tested`，`evidence` 写为 `(M1 阶段未执行测试)`。
   - M2 模式下报告 §5（UI 审计）与 §6（AI 味检测）渲染为 `_未执行（M2 mode）_`；总评分与 AI 味指数表格填 `N/A`。
2. **加载所有中间产物**
   - 按 §输入表读取存在的文件；缺失项跳过并记录到 `report.meta.missingArtifacts[]`。
3. **校验完整性**（按 §判定与重试）
4. **填充模板**
   - 加载 [templates/qa-report.md](../templates/qa-report.md)，替换全部 `{{占位符}}`。
   - 每条 AC 必须输出 `status` 字段；未提供则写 `Not Tested` 并在 `meta.warnings[]` 追加 `ac-<id>-no-status`。
   - 失败项（M2+）严格沿用 [Docs/03-验收标准框架.md §6](../../Docs/03-验收标准框架.md) 的描述模板（期望 / 实际 / 复现步骤 / 相关文件 / 建议修复 / 严重程度 / 证据）。
   - M1 模式下"总体结论"固定为 **`暂缓判定（M1 mode：仅理解需求）`**。
5. **写入报告**
   - 写到 `config.reportPath`（默认 `./qa-report.md`）。
   - **`reportPath` 优先级**：会话级指令（如用户在本轮对话中显式指定 `--report-path=...`）> `qa-agent.config.yaml.reportPath` > 默认 `./qa-report.md`。会话级覆盖只对**本轮**生效，不持久化进配置。
   - 同步复制到 `.qa-agent/run/<ts>/qa-report.md`。
   - 若用户未授权写项目根目录，仅写 run 目录副本，并在终端提示用户手动复制。
6. **回写状态**
   - `state.json` 追加：
     ```json
     {"skill": "07", "status": "ok", "mode": "M1 (requirements-only)", "reportPath": "..."}
     ```

---

## 工具要求

- **必需**：`read-file`、`write-file`
- **可选**：无

---

## 输出

| 文件 | 说明 |
|------|------|
| `<reportPath>` | 最终报告（默认 `./qa-report.md`） |
| `.qa-agent/run/<ts>/qa-report.md` | 报告副本（始终写入） |
| `.qa-agent/run/<ts>/state.json` | 进度追加 |

---

## 判定与重试

| 校验项 | 通过条件 | 不通过的处置 |
|--------|---------|------------|
| 模板占位符全部替换 | 报告中不再含 `{{...}}` 字面量 | 列出未替换占位符，重跑填充 1 次；仍残留则中止 |
| AC 状态完备 | 每条 AC 都有 `status` ∈ `{Pass, Fail, Blocked, Skipped, Not Tested}` | 缺失项强制改为 `Not Tested` 并写 warning |
| 能力声明存在 | 报告头部含 §能力声明，且与 `capabilities.json` 一致 | 重新填充 |
| 来源可追溯 | 每条需求引用至少 1 个 `source.file` | 缺失项标注 `provenance: unknown` |
| M1 一致性 | M1 mode 下不出现 Pass/Fail/Blocked 状态、不引用截图/日志路径 | 自动清洗为 `Not Tested` |

---

## 降级

- **`requirements.json` 缺失**：写出"骨架报告"，标题区注明 `skill-01-missing`，结论固定 `不合格（无法验收：缺少需求理解产物）`，并提示用户重跑 skill 01。
- **`write-file` 不可用**：把完整报告内容打印到宿主 Agent 的标准输出并请求用户保存，`state.json` 标记 `write-failed`。
- **模板文件丢失或损坏**：使用内置最小模板（`# QA Report` + 列表）兜底，并在 warnings 中提示。
