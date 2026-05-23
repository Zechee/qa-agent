# QA Report — {{projectName}}

> **运行模式：{{mode}}**
> 时间戳：{{timestamp}}
> 报告生成器：QA-Agent（上下文工程包）
> 配置文件：{{configPath}}

{{m1ModeBanner}}
<!--
M1 mode 时此处必须出现以下提示（由 skill 07 注入）：
> ⚠️ **M1 mode：仅理解需求，未执行测试。** 本报告所有 AC 状态均为 `Not Tested`，
> 不构成最终验收结论；请在 M2+ 阶段补充功能测试后重新生成完整报告。

M2 mode 时改为：
> ℹ️ **M2 mode：已执行功能测试，UI 审计与 AI 味检测未运行。** 本报告的
> Pass/Fail/Blocked 仅反映 functional 维度结果；请在 M3+ 补全 UI / AI 味后重跑。
-->

---

## 1. 能力声明

> 来源：`.qa-agent/run/{{timestamp}}/capabilities.json`

| 抽象能力 | 是否具备 | 缺失时的影响 |
|---------|---------|------------|
| `read-file` | {{cap.read-file}} | 必备 |
| `write-file` | {{cap.write-file}} | 必备 |
| `run-command` | {{cap.run-command}} | 必备 |
| `browser-control` | {{cap.browser-control}} | 缺失：跳过浏览器测试与 UI 审计 |
| `http-request` | {{cap.http-request}} | 缺失：以 curl 替代 |
| `vision-judge` | {{cap.vision-judge}} | 缺失：AI 味检测降级为纯规则 |

**降级策略**：
{{capabilityFallbacks}}

---

## 2. 总览

| 指标 | 数值 |
|------|------|
| 需求总数 | {{requirements.count}}（must {{requirements.mustCount}} / should {{requirements.shouldCount}} / nice {{requirements.niceCount}}） |
| AC 总数 | {{ac.count}} |
| Pass | {{ac.passCount}} |
| Fail | {{ac.failCount}} |
| Blocked | {{ac.blockedCount}} |
| Skipped | {{ac.skippedCount}} |
| Not Tested | {{ac.notTestedCount}} |
| 总评分 | {{score}} <!-- M1/M2 mode: `N/A` --> |
| AI 味指数 | {{aiTasteIndex}} <!-- M1/M2 mode: `N/A` --> |

> M2 mode：总评分与 AI 味指数为 `N/A`。本轮仅基于**功能测试结果**出具结论；
> UI 审计与审美评分需 M3 阶段跟进。

---

## 3. 需求来源

{{sourcesList}}
<!--
每行格式：
- `<file>` — 由 skill 01 抽取 {{n}} 条需求
若 meta.fallback = inferred-from-code，则在此区块顶部输出：
> ⚠️ **来源不充分**：本次需求由代码与 README 推断，建议补充 PRD 后重跑。
-->

---

## 4. 需求与 AC 详情

{{#each requirements}}
### {{id}} · {{title}}  `priority: {{priority}}` · `category: {{category}}`

> 来源：[`{{source.file}}` {{source.locator}}]({{source.file}})

{{description}}

{{#each ac}}
#### {{id}} — `status: {{status}}` · `method: {{testMethod}}` · `priority: {{priority}}`

- **Given** {{given}}
- **When** {{when}}
- **Then**
{{#each then}}
  - {{this}}
{{/each}}

- **期望证据**：{{evidenceExpected}}
- **实际证据**：{{evidencePath}} <!-- M1 mode: `(M1 阶段未执行测试)` -->
- **修复建议**：{{suggestion}} <!-- M1 mode: `—` -->

{{#if isFail}}
<!--
失败项严格沿用 Docs/03-验收标准框架.md §6 模板，由 skill 07 在 M2+ 注入：

##### ❌ [{{requirementId}} / {{id}}] {{title}}

**期望**：{{expected}}
**实际**：{{actual}}

**复现步骤**：
{{#each reproSteps}}
{{@index1}}. {{this}}
{{/each}}

**相关文件**：
{{#each relatedFiles}}
- `{{file}}:{{locator}}`
{{/each}}

**建议修复**：{{suggestion}}

**严重程度**：{{severity}}
**证据**：{{#each evidence}}[{{kind}}]({{path}}){{#unless @last}} · {{/unless}}{{/each}}
-->
{{/if}}
{{#if isBlocked}}
<!--
Blocked 项补充 reason：

##### ⛔ [{{requirementId}} / {{id}}] {{title}} — Blocked
**原因**：{{reason}}
**需要的补救动作**：{{suggestion}}
-->
{{/if}}
{{/each}}

---
{{/each}}

---

## 5. UI 审计

{{uiAuditSection}}
<!-- M1 / M2 mode：本节输出 `_未执行（<mode>）_`。 -->

---

## 6. AI 味检测

{{aiTasteSection}}
<!-- M1 / M2 mode：本节输出 `_未执行（<mode>）_`。 -->

---

## 7. 修复建议（按优先级排序）

{{suggestionsList}}
<!--
M1 mode：输出 `_暂无修复建议（未执行测试）_`。

M2+ 排序规则（由 skill 07 实现）：
  主键 1：severity 降序：Critical > High > Medium > Low
  主键 2（同 severity）：需求 priority 降序：must > should > nice
  主键 3（同 priority）：AC id 升序（保证可重复）
每条渲染为：
  - **[<severity>]** `<acId>` · 需求 `<requirementId>` · priority=<must|should|nice>
    建议：<suggestion>
    证据：<evidence[0].path>
-->

---

## 8. 总体结论

> {{overallVerdict}}
<!--
M1 mode 固定为：
> **暂缓判定（M1 mode：仅理解需求）** — 已抽取 {{requirements.count}} 条需求、生成 {{ac.count}} 条 AC，
> 请在 M2+ 阶段补充功能测试后重新生成完整报告。

M2+ 按 Docs/03-验收标准框架.md §3.2 三档判定出结论：

  | 条件 | 结论 |
  |------|------|
  | 所有 must AC 通过，且 ≥ 80% should 通过 | ✅ 合格 |
  | 所有 must 通过，但 should 通过率 < 80% | ⚠️ 有条件合格 |
  | 任一 must 失败（含被 Blocked 的 must） | ❌ 不合格 |

M2 mode 输出示例（must 失败不合格）：
> ❌ **不合格**（M2 mode）— must 需求中有 {{mustFailCount}} 条未通过（包含：{{mustFailIds}}）。
> UI / AI 味未评估，保留到 M3 重跑。
-->

---

## 9. Meta

- 缺失的中间产物：{{meta.missingArtifacts}}
- 警告：{{meta.warnings}}
- 截断 / 降级：{{meta.fallback}}
- Run 目录：`.qa-agent/run/{{timestamp}}/`
