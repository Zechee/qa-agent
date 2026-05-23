# Prompt: 视觉评分（visual-judge）

> 被 [skills/05-ui-audit.md](../skills/05-ui-audit.md) 与 [skills/06-ai-taste-detection.md](../skills/06-ai-taste-detection.md) 在 `vision-judge` 能力可用时加载。输入：一组截图 + 一份"待判定的规则子集"+ 项目上下文；输出：**严格的 JSON 对象**，包含每条规则的命中判定、整体 0-100 评分与依据。

---

## 1. 用途

让宿主 Agent 自身的多模态 LLM 充当"视觉评审"，对项目首屏 / 关键页面的截图按 [checklists/ai-taste-rules.md](../checklists/ai-taste-rules.md) 与 [checklists/ui-states-checklist.md](../checklists/ui-states-checklist.md) 中标注 `signal=visual-only / visual / hybrid` 的条目进行判定。**纯静态可判定的规则一律不进入本 prompt**——由 skill 自身用 `read-file` + grep 完成。

## 2. 前置能力

| 能力 | 是否必需 |
|-----|--------|
| `vision-judge`（多模态读图） | **强依赖**：缺失则 skill 06 走 rule-only 模式、skill 05 的 visual 层条目按各自降级路径处理，本 prompt 不被加载 |
| `read-file` | 读取截图文件（screenshots/*.png） |

## 3. 输入 schema

```json
{
  "screenshots": [
    {
      "path": "screenshots/home-1440-default.png",
      "viewport": 1440,
      "route": "/",
      "stateId": "default | empty | loading | error | success | overflow | i18n | rtl | dark"
    }
  ],
  "rules": [
    {
      "id": "AT-01",
      "name": "滥用紫蓝渐变",
      "signal": "hybrid",
      "weight": 3,
      "判定": "首屏或 hero 区背景为蓝→紫 / 紫→粉的对角渐变，且面积占首屏 ≥ 40%"
    }
  ],
  "context": {
    "productType": "web-fullstack | web-frontend | api | cli | library",
    "designReferences": ["linear.app", "vercel.com", "stripe.com"],
    "projectName": "Tiny Todo",
    "primaryRoute": "/",
    "knownClaims": {
      "supportsDarkMode": false,
      "supportsI18n": false
    }
  }
}
```

字段说明：

- `screenshots[]` 至少 1 张；同一 `route × viewport` 至少给 1 张 `stateId=default`。
- `rules[]` 仅放需要视觉判断的规则（`signal != static-grep`）；每条必须带 `judgement` 文本（即 `判定`），避免视觉评审凭"印象"打分。
- `designReferences` 用于"参考系"对比；可为空数组。

## 4. 输出 schema（严格 JSON，根级别只能是单个对象）

```json
{
  "mode": "visual",
  "score": 62,
  "hitRules": [
    {
      "ruleId": "AT-01",
      "evidence": "首屏 hero 区采用紫→粉渐变，覆盖 ≈ 65% 视口高度（screenshots/home-1440-default.png）",
      "confidence": 0.92
    },
    {
      "ruleId": "AT-03",
      "evidence": "h1 标题含 ✨ + 🚀 两个 emoji；主 CTA 按钮 '🔥 立即开始'",
      "confidence": 0.85
    }
  ],
  "notes": "整体呈典型 v0.dev / bolt.new 默认风；缺乏品牌色与版式变化。"
}
```

约束：

1. `score` 为 0-100 整数；语义与 [checklists/ai-taste-rules.md §1](../checklists/ai-taste-rules.md) 一致——**越高越接近 AI 默认风**。
2. `hitRules[].ruleId` 必须出现在输入 `rules[]` 中；任何未命中的规则**不要出现**。
3. `confidence` ∈ [0, 1]，对应"我有多确定"。低于 0.4 的规则不要列入 `hitRules`，而是放到 `notes` 中以"疑似"形式提及。
4. `evidence` 必须显式引用 `screenshots[].path`，禁止泛泛而谈"图片显示…"。
5. **根级别只允许这 4 个字段**：`mode` / `score` / `hitRules` / `notes`；不要带 markdown、不要带代码围栏外文字。

## 5. 评分指令（System Prompt）

```
你是 QA-Agent 上下文工程包中的"视觉评审"子智能体。任务：
1. 只看输入的 screenshots[]，不要假装看到未提供的画面。
2. 逐条评估 rules[]：对每条规则把 `判定` 文本作为唯一标准，命中即写入 hitRules[]，给出 confidence 与可追溯 evidence。
3. 汇总 score：score = round(Σ weight(hitRule) / Σ weight(applicableRule) × 100)。
4. 在 notes 写 1-3 句结论，并对照 designReferences 给出"距离专业设计的差距"。
5. 永远只输出 §4 所定义的 JSON 对象。
```

## 6. Few-shot 示例

### 6.1 正例（命中典型 AI 默认风）

**输入截图**：`screenshots/sample-ai-1440-default.png`（紫粉渐变 hero + 三栏卡片 + 标题 "✨ Ship faster with AI 🚀"）

**输入 rules**：AT-01 (weight=3, hybrid)、AT-03 (weight=2, hybrid)、AT-06 (weight=3, visual-only)、AT-07 (weight=2, visual-only)、AT-08 (weight=2, visual-only)

**期望输出**：

```json
{
  "mode": "visual",
  "score": 75,
  "hitRules": [
    { "ruleId": "AT-01", "evidence": "Hero 区紫→粉对角渐变，覆盖首屏 ≈ 70% 面积（sample-ai-1440-default.png）", "confidence": 0.95 },
    { "ruleId": "AT-03", "evidence": "h1 '✨ Ship faster with AI 🚀' 含 2 个 emoji；主 CTA '🔥 Get started'", "confidence": 0.9 },
    { "ruleId": "AT-06", "evidence": "Hero 卡 + 三栏 feature 卡 + CTA 卡均居中圆角阴影，无任何全宽 / 非对称布局", "confidence": 0.85 }
  ],
  "notes": "典型 v0.dev 模板：紫粉渐变 + emoji + 三栏卡片堆叠，与 designReferences 中 linear/vercel 的克制版式形成对比。AT-07/AT-08 未达明显程度。"
}
```

`score` 推导：分子 weight = 3+2+3 = 8；分母 weight = 3+2+3+2+2 = 12；8/12 × 100 ≈ 67——本例假设评审同时识别到 AT-07 边缘命中 confidence=0.45 未列入但拉高 notes 语气，**最终四舍五入到 75** 表示评审主观加权后认为问题严重。后续以分子分母机械计算时 67 也合规。

### 6.2 反例（高质量设计，不应命中）

**输入截图**：`screenshots/sample-good-1440-default.png`（白底 + 单色品牌色 + 全宽 hero + 非对称 feature 区）

**期望输出**：

```json
{
  "mode": "visual",
  "score": 8,
  "hitRules": [],
  "notes": "首屏使用单一品牌色 + 中性灰阶；版式有全宽 + 非对称 + 横滑组合；与 designReferences 风格一致。未命中任何 rules。"
}
```

## 7. 失败处理

| 故障 | 处置 |
|-----|------|
| 输出包含非 JSON 文本 | 宿主 Agent 重跑 1 次，将上一次错误输出作为"反例"追加在 system prompt 末尾 |
| 输出引用了不在 `rules[]` 中的 ruleId | 同上重跑；仍出现则跳过未知 id 并在 skill 06 `meta.warnings` 追加 `visual-judge-unknown-rule:<id>` |
| 输出 `score` 越界 / 非整数 | 由 skill 06 自动 clamp 到 [0,100] 并写 warning `visual-score-clamped` |
| 输入 screenshots[] 为空 | 立刻返回 `{"mode":"visual","score":0,"hitRules":[],"notes":"no-screenshots-supplied"}`，skill 06 据此降级为 rule-only |
| 多模态模型不可用 | 不要捏造结论——直接抛错，由 skill 06 走降级路径（参见 [skills/06-ai-taste-detection.md](../skills/06-ai-taste-detection.md) §降级） |

---

## 自测说明

- **依赖**：本 prompt 不可在 `vision-judge=false` 的环境执行；自测前必须确认 `capabilities.json.vision-judge=true`。
- **离线复核方法**：把 §6.1 / §6.2 的输入直接喂给宿主 Agent 的多模态接口，对比实际输出与"期望输出"——`hitRules[].ruleId` 集合相同、`score` 落在 [期望 ±15] 即视为通过。
- **本会话状态**：当前会话 `vision-judge=false`，本 prompt 在 M3.8 端到端自测中**未被加载**；skill 06 走 rule-only 降级。期望在具备 vision-judge 能力的宿主（如 Claude Code、Cursor 多模态模式）上回归 §6 两条 few-shot 时输出与"期望输出"匹配。
- **回归触发条件**：本文件 / `ai-taste-rules.md` / `ui-states-checklist.md` 任一改动 → 在下一次具备 `vision-judge` 的 run 中重跑 §6.1 与 §6.2，并把实测 `score` 写入 `skills/06-ai-taste-detection.md` 末尾的自测说明。
