# Skill 06: AI 味检测（AI Taste Detection）

> 状态：M3 完整版。**本 skill 是 7 步流程的第六步**，在 skill 05 的 UI 审计之后、skill 07 的报告生成之前执行；产出 `ai-taste.json` 与报告 §6 片段 `{{aiTasteSection}}`。**双通道**：静态规则（grep 源码 + tailwind / package.json）+ 视觉评审（截图 → [prompts/visual-judge.md](../prompts/visual-judge.md)）；按能力可用性自动切到 `full / rule-only / blocked` 三种模式。

---

## 目标

为项目打一个 **0-100 的 AI 味分**（越高越"像 v0.dev / bolt.new / Cursor 默认产出"），并给出 ≤ 3 条最具说服力的 evidence。本 skill **只描述现象，不教整改**——整改建议交由 skill 07 在报告 §6 末尾按 evidence 自动生成。

---

## 输入

1. `.qa-agent/run/<ts>/profile.json`
   - `productType`：非 web（api / cli / library）→ 整 skill `NotApplicable`，仅保留 §6 文案"本项目无可视化产物，未进行 AI 味检测"。
   - `frameworks`、`stack`：决定 grep 的入口（如 Tailwind / shadcn / chakra）。
2. `.qa-agent/run/<ts>/launch.json`、`ui-audit.json` —— 取 `screenshots/` 路径与 `routes[]`。
3. `.qa-agent/run/<ts>/capabilities.json` —— `vision-judge` 决定走 full 还是 rule-only。
4. `.qa-agent/run/<ts>/config.resolved.json` —— 取 `audit.aiTaste.threshold`（默认 50，对应"明显 AI 味"分界）。
5. [checklists/ai-taste-rules.md](../checklists/ai-taste-rules.md) —— 10 条规则（AT-01..AT-10），每条带 `signal ∈ {static-grep, visual-only, hybrid}` 与 `weight`。
6. [prompts/visual-judge.md](../prompts/visual-judge.md) —— 仅在 `vision-judge=true` 时加载。

## 工具要求

- 必需：`read-file`、`write-file`
- 可选：`vision-judge`（缺失走 §降级 a）、`run-command`（用于 grep 加速 / 抓取 tailwind 配置）
- 不需要 `browser-control`——视觉评分复用 skill 05 已产出的截图；若 skill 05 未跑成功（`ui-audit.json.status=Blocked`），本 skill 也走 rule-only。

---

## 步骤

### 1. 前置检查

- `productType ∈ {api, cli, library}` → 写 `ai-taste.json = {status:"NotApplicable", reason:"non-web-project", mode:"none"}`，跳到 §输出。
- 加载 [ai-taste-rules.md](../checklists/ai-taste-rules.md) 全部 10 条规则，按 `signal` 分桶：
  - `static-grep` 桶：纯靠源码 / 配置可判断（如 AT-10 tailwind config 未扩展、AT-05 README 默认结构、AT-09 多 emoji 注释）。
  - `visual-only` 桶：必须看截图才能判断（如 AT-06 居中三栏卡片、AT-07 圆角阴影泛滥、AT-08 默认配色）。
  - `hybrid` 桶：源码可拿到弱信号、视觉确认强信号（如 AT-01 紫蓝渐变 className + 截图、AT-02 默认 emoji 在 jsx + 截图、AT-03 emoji 标题、AT-04 占位 Lorem）。

### 2. 静态通道（始终执行）

- 对每条 `static-grep` 与 `hybrid` 规则：
  - 按规则注释中给出的 grep pattern 在 `src/` / `app/` / `pages/` / `tailwind.config.*` / `package.json` / `README.md` 上扫描。
  - 命中即记录 evidence：`{ source:"static", ruleId, file, line, snippet }`。
  - 同一规则在多个文件命中只记 1 条 evidence（取首次），但 `confidence` 提升到 `min(1.0, 0.5 + 0.1 * hits)`。
- 静态分中间结果：
  ```
  staticScore = round( Σ weight(staticHit) / Σ weight(staticBucket + hybridBucket) * 100 )
  ```
  > 注：仅 `static-grep` + `hybrid` 进 denominator；`visual-only` 不进静态分母。

### 3. 视觉通道（按能力切换）

- `capabilities.vision-judge=true` **且** `ui-audit.json.status` ≠ `Blocked`：
  1. 从 `ui-audit.json.routes[]` 中挑出 `viewport=1440` 且 `stateId=default` 的截图集合（每 route 1 张，最多 6 张）。
  2. 把这些截图 + `visual-only` 桶 + `hybrid` 桶（带 `判定` 文本）按 [prompts/visual-judge.md §3](../prompts/visual-judge.md) 的 schema 喂入。
  3. 接收输出：
     ```json
     { "mode":"visual", "score":62, "hitRules":[...], "notes":"..." }
     ```
  4. 把每条 `hitRules[i]` 转成 evidence：`{ source:"visual", ruleId, screenshotPath, confidence, note }`。
  5. visualScore = 输出的 `score`。
- `vision-judge=false` 或 skill 05 Blocked → §降级 a（rule-only）。

### 4. 合并打分

- `mode=full`（两路都跑成功）：
  - **以视觉分为主**：`finalScore = visualScore`。
  - 静态命中作为 evidence 补充与 audit trail，写入 `breakdown.static`；不重复加分（视觉模型已可看到这些元素）。
- `mode=rule-only`（只有静态通道）：
  - `finalScore = round( Σ weight(staticHit) / 11 * 100 )`
    - 分母 11 = `ai-taste-rules.md` 中 `static-grep` + `hybrid` 桶的权重总和（与 [ai-taste-rules.md §1](../checklists/ai-taste-rules.md#1-评分方法) 一致）。
  - 仅 rule-only 时显式 clamp：`finalScore = min(finalScore, 70)`（无视觉证据不允许标"严重"）。
- `mode=blocked`：两路都不可执行（罕见：源码也读不到） → 写 `ai-taste.json = {status:"Blocked", reason:"both-channels-failed"}`。
- verdict 区间（与 [ai-taste-rules.md §1.2](../checklists/ai-taste-rules.md#12-分档) 对齐）：
  | finalScore | 档位 |
  |-----------|-----|
  | < 30 | 良好（design taste OK） |
  | 30-49 | 可接受（轻微 AI 味） |
  | 50-69 | 明显 AI 味（命中 threshold） |
  | ≥ 70 | 严重 AI 味 |

### 5. evidence 排序与截断

- 全部 evidence 按 `weight × confidence` 降序，取 Top 5。
- 写入 `ai-taste.json.evidence[]`；其余进 `meta.allEvidence[]`。

### 6. 写入产物

- `.qa-agent/run/<ts>/ai-taste.json`（schema 见 §输出）。
- `state.json.ai-taste = { score, mode, threshold, verdict }`。
- 生成 `report-fragments/ai-taste.md`，由 skill 07 注入到报告 §6。
  - 结构：分档徽标 / 总分 / mode / Top 5 evidence 列表 / 一句话总结。
  - 长度 ≤ 50 行。

---

## 输出

`ai-taste.json` schema：

```json
{
  "status": "Pass | Fail | Blocked | NotApplicable",
  "score": 62,
  "mode": "full | rule-only | blocked | none",
  "verdict": "良好 | 可接受 | 明显 | 严重",
  "threshold": { "passUnder": 30, "warnUnder": 70, "configured": 50 },
  "breakdown": {
    "static": {
      "score": 45,
      "hits": [
        { "ruleId": "AT-10", "weight": 1, "file": "tailwind.config.ts", "line": 6, "snippet": "extend: {}" },
        { "ruleId": "AT-01", "weight": 3, "file": "src/app/page.tsx", "line": 12, "snippet": "from-purple-500 via-pink-500 to-rose-500" }
      ]
    },
    "visual": {
      "score": 62,
      "hits": [
        { "ruleId": "AT-01", "screenshotPath": "screenshots/home-1440-default.png", "confidence": 0.9, "note": "首屏 hero 紫粉渐变 ≈ 65% 面积" }
      ]
    }
  },
  "evidence": [
    {
      "ruleId": "AT-01",
      "source": "visual",
      "weight": 3,
      "confidence": 0.9,
      "ref": "screenshots/home-1440-default.png",
      "note": "首屏 hero 紫粉渐变 ≈ 65% 面积"
    }
  ],
  "meta": {
    "degradations": ["vision-judge-missing"],
    "allEvidence": [ /* 其余非 Top 5 */ ],
    "generatedAt": "2026-05-22T20:00:00Z"
  }
}
```

`report-fragments/ai-taste.md` 模板：

```markdown
## 6. AI 味检测

- 总分：62 / 100（**明显 AI 味**）
- 模式：rule-only（vision-judge 不可用，已 clamp 到 ≤ 70）
- 阈值：< 30 良好 / 30-49 可接受 / 50-69 明显 / ≥ 70 严重

### Top 5 命中

1. **AT-01 滥用紫蓝渐变**（weight=3）`src/app/page.tsx:12` → `from-purple-500 via-pink-500 to-rose-500`
2. **AT-03 emoji 装饰标题**（weight=2）`src/app/page.tsx:18` → `✨ Tiny Todo 🚀`
3. ...

### 一句话总结

首屏紫粉渐变 + 双 emoji 标题 + Tailwind 默认未扩展，命中 v0.dev 模板典型组合；建议替换为单色品牌色、移除装饰 emoji、并在 tailwind.config 中扩展 brand 调色板。
```

---

## 判定与重试

| 现象 | 处置 |
|-----|------|
| static 通道 grep 0 命中且 visual 通道也 0 命中 | `status=Pass`、`score` 取 visualScore（或 rule-only 下的 0），verdict 落"良好" |
| visual-judge 输出非法 JSON | 按 [prompts/visual-judge.md §7](../prompts/visual-judge.md) 重跑 1 次；仍失败 → 降级到 rule-only，`meta.degradations` 追加 `visual-judge-malformed` |
| `finalScore ≥ configured threshold` | `status=Fail`（注意：是"检测出问题"而非"项目不能发布"——是否阻塞由 skill 07 综合所有维度决定） |
| `finalScore < configured threshold` | `status=Pass` |
| evidence 全部为静态命中（hits ≥ 3）但 score < 30 | 校验 §4 合并公式；正常情况不应出现，出现即写 warning `score-evidence-mismatch` |
| skill 异常 | 重试 1 次；仍失败 → `status=Blocked`，reason `internal-error` |

---

## 降级

### a. `vision-judge` 不可用（rule-only）

- 仅执行 §2（静态通道）；不加载 [prompts/visual-judge.md](../prompts/visual-judge.md)。
- `mode = "rule-only"`，`finalScore` 按 §4 rule-only 公式计算并 clamp ≤ 70。
- `meta.degradations += ["vision-judge-missing"]`。
- 报告 §6 显式标注："本次 run 缺少 vision-judge 能力，AI 味分只反映静态特征，未对截图整体观感作判断；建议在多模态宿主上回归。"

### b. skill 05 Blocked（截图不可用）

- 视觉通道无法执行，等价 §降级 a。
- 静态通道仍可执行（不依赖截图）。

### c. 项目不是 web（api / cli / library）

- 整 skill `NotApplicable`，§6 文案："本项目无可视化产物，AI 味检测不适用。"

### d. read-file 或 write-file 不可用

- 由 skill 00 拦截；本 skill 不重复处理。

---

## 自测说明

- **正向回归**：M3.5 在 `.qa-agent/examples/sample-todo-app/` 埋设 UI-BUG-C（紫粉渐变 hero + ✨🚀 emoji 标题），预期：
  - rule-only 模式：staticScore 命中 AT-01 + AT-03 + AT-10 → score ≈ round((3+2+1)/11 × 100)= 55，clamp ≤ 70 不触发，verdict = "明显 AI 味"。
  - full 模式（具备 vision-judge）：visualScore 预期 60-75。
  - DoD：finalScore ≥ 50 且 evidence 中含 AT-01。
- **反向回归**：在 `.qa-agent/examples/ai-taste-cases/case-good/` 上 score 应 < 30、`evidence=[]`。
- **回归触发**：本文件、`ai-taste-rules.md`、`prompts/visual-judge.md` 任一改动。
- **本会话执行情况**：M3.8 run 用 rule-only 模式，对 sample-todo-app 实测 score 写入 [progress.md](../../memories/repo/progress.md)（如可访问）与本次 run 的 `ai-taste.json`。
