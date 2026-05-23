# Skill 01: 需求理解（Understand Requirements）

> 状态：M1 完整版。本 skill 是 7 步流程的第一步，**唯一**产出"需求清单 + 验收标准（AC）"两份中间 JSON，供 skill 02-06 使用。M1 阶段允许在 skill 02-06 缺失的情况下直接跳到 skill 07。

---

## 目标

从项目自带的文档与代码线索中抽取**结构化需求**，并为每条需求生成**可验证的验收标准（AC）**，写入 `.qa-agent/run/<timestamp>/requirements.json` 与 `ac-list.json`。每条需求与 AC 都必须可追溯到原始来源（文件路径 + 行号或区段）。

---

## 输入

1. **配置**：`.qa-agent/run/<timestamp>/config.resolved.json`（由 [AGENTS.md](../AGENTS.md) §6 写入）。
   - `requirements.source`：主需求文档路径（可空）
   - `requirements.extraFiles[]`：补充文档路径
2. **项目文件**（按优先级查找）：
   1. `config.requirements.source` 指定的文件
   2. 项目根的 `README.md` / `README*.md`
   3. `docs/` 或 `doc/` 目录下所有 markdown（`PRD*.md`、`requirements*.md`、`spec*.md` 优先）
   4. `package.json` / `pyproject.toml` / `requirements.txt` / `pom.xml` / `go.mod`（用于辅助识别项目能力与依赖隐含的需求）
   5. 可见的路由 / 入口文件（`pages/`、`app/`、`routes/`、`src/main.*`）—— 仅在缺少需求文档时使用，详见 §降级
3. **能力**：`.qa-agent/run/<timestamp>/capabilities.json` 中的 `read-file` 必须为 true。

---

## 步骤

1. **读取配置与能力**
   - 加载 `config.resolved.json` 与 `capabilities.json`；若 `read-file=false`，立即中止并要求用户提供能力。
2. **定位需求文档**
   - 按 §输入的优先级列表依次探测，把命中的文件路径写入临时列表 `sources[]`。
   - 若 `sources` 为空，进入 §降级。
3. **抽取需求**
   - 加载 [prompts/extract-requirements.md](../prompts/extract-requirements.md)，把 `sources[]` 的全文（必要时截断到模型上下文）连同 prompt 一并交给宿主 Agent 自身的 LLM 推理。
   - 强制 LLM 输出符合 [templates/qa-report.schema.json](../templates/qa-report.schema.json) 中 `Requirement` 定义的 JSON 数组。
   - 校验：每条需求必须有 `id`、`title`、`priority`、`source.file`、`source.locator`（行号区间或锚点）。**任何缺字段的条目就地丢弃并重试一次**；二次仍失败则把该条标记为 `extraction-failed` 并保留原文 snippet。
4. **生成验收标准（AC）**
   - 对每条需求加载 [prompts/generate-ac.md](../prompts/generate-ac.md)，让 LLM 输出 Given-When-Then 列表（参见 [templates/ac-format.md](../templates/ac-format.md)）。
   - 强制约束：
     - 每条 `must` 需求至少 1 条 AC；建议拆 2-3 条。
     - 每条 AC 必须含 `testMethod`（`browser` / `http` / `cli` / `static` / `manual` 之一）。
     - 每条 AC 写明 `evidenceExpected[]`（截图 / DOM 快照 / HTTP 响应 / 文件+行号）。
   - 校验：AC 数量 ≥ `must` 需求数。不满足则**针对缺失需求重跑 prompt**一次，仍缺失则在报告中标注 `ac-coverage-gap`。
5. **写入产物**
   - `requirements.json`：扁平数组 + 顶部 `meta`（生成时间、sources、LLM 模型名、token 估算）。
   - `ac-list.json`：扁平数组 + 顶部 `meta`，每条 AC 含 `requirementId` 反向引用。
   - 两份文件必须能用 [templates/qa-report.schema.json](../templates/qa-report.schema.json) 校验通过。
6. **回写状态**
   - 在 `.qa-agent/run/<timestamp>/state.json`（若不存在则创建）追加：
     ```json
     {"skill": "01", "status": "ok", "counts": {"requirements": N, "ac": M}}
     ```

---

## 工具要求

- **必需**：`read-file`、`write-file`
- **可选**：无（本 skill 不启动项目、不打开浏览器）
- **LLM 推理**：依赖宿主 Agent 自身

---

## 输出

| 文件 | 说明 | Schema 节点 |
|------|------|-----------|
| `.qa-agent/run/<ts>/requirements.json` | 结构化需求列表 | `Requirement[]` |
| `.qa-agent/run/<ts>/ac-list.json` | 验收标准列表 | `AcceptanceCriterion[]` |
| `.qa-agent/run/<ts>/state.json` | skill 进度追加 | — |

字段定义见 [templates/qa-report.schema.json](../templates/qa-report.schema.json)。

---

## 判定与重试

| 校验项 | 通过条件 | 不通过的处置 |
|--------|---------|------------|
| 来源可追溯 | 每条需求与 AC 都有 `source.file` + `source.locator`（行号或 markdown 锚点） | 重跑 prompt 1 次；仍缺则该条降级为 `provenance: weak` 并在报告中标注 |
| must 覆盖率 | 每条 `must` 需求至少 1 条 AC | 针对缺失项重跑；仍缺则 `ac-coverage-gap` |
| Schema 合规 | 两份 JSON 通过 schema 校验 | 重跑 1 次；仍失败则中止并写 `state.json: failed` |
| 数量合理 | `5 ≤ requirements.length ≤ 50`、`AC ≤ 200` | 超量时按 `priority` 截断（保留所有 must）并记录 `truncated: true` |

---

## 降级

- **无需求文档**：当 `sources[]` 为空：
  1. 把 README（哪怕只有几行）+ `package.json` 的 `description`/`scripts` + 顶层路由文件列表合并为"伪文档"，仍走 §步骤 3-4。
  2. 在 `requirements.json.meta.fallback` 写入 `inferred-from-code`。
  3. 在最终报告头部显式提示："**来源不充分**：本次需求由代码与 README 推断，建议补充 PRD 后重跑。"
- **LLM 多次输出格式漂移**：在 prompt 末尾追加"上一次输出错误示例"作为反例，重试 1 次；仍失败则写 `extraction-failed`。
- **跨语言文档**：保持原语言，不翻译；AC 描述使用与原文一致的语言。
