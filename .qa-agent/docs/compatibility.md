# 宿主兼容性矩阵（Compatibility Matrix）

> 本文档记录 4 个主流宿主 Agent 在执行 `.qa-agent/` 流程时的能力覆盖、降级路径与已验证程度。**仅 GitHub Copilot 在本仓库本会话中完成全链路自测**；其余宿主的格子标注 ⚠️ 表示**未亲自验证、由能力文档推断**，请使用者首次在该宿主上跑通后回填本表并提 PR。

## 一、7 项抽象能力对照

| 能力（AGENTS.md §3）       | Codex (OpenAI) | Claude Code | Cursor | GitHub Copilot Chat |
|---------------------------|:--------------:|:-----------:|:------:|:-------------------:|
| read-file                 | ✅              | ✅           | ✅      | ✅                   |
| write-file                | ✅              | ✅           | ✅      | ✅                   |
| run-command（shell）      | ✅              | ✅           | ✅      | ✅                   |
| browser-control           | ⚠️ 视部署       | ⚠️ MCP 可选  | ⚠️ MCP 可选 | ❌（本会话宿主缺）   |
| http-request              | ✅（可用 curl） | ✅           | ✅      | ✅                   |
| vision-judge（看图打分）  | ✅（GPT-4o 内置）| ✅（Claude 多模态）| ⚠️ 取决于所选模型 | ❌（本会话宿主缺）  |
| data-isolation（沙箱）    | ✅              | ✅           | ✅      | ✅                   |

> **说明**：⚠️ 不代表"不能用"，而是"**当前文档未亲自验证**"。一旦在该宿主上跑通自测，请把 ⚠️ 改成 ✅ 并在 §三 中追加复现要点。

## 二、降级路径速查

| 缺失能力              | 由哪个 skill 触发降级                 | 降级动作                                              | 报告中的标记             |
|----------------------|---------------------------------------|------------------------------------------------------|--------------------------|
| browser-control      | skill 04（browser AC）/ skill 05      | skill 04：尝试拆解为 http + static 组合；skill 05：整体 Blocked | `degraded-from-browser` / `capability-missing:browser-control` |
| http-request         | skill 04（http AC）                   | 改用 `run-command` + `curl -i`                       | 透明降级，无额外标记      |
| vision-judge         | skill 06（视觉通道）/ skill 05（视觉判定） | skill 06：进入 `rule-only` 模式，分数封顶 70；skill 05：单条规则按 `prompts/visual-judge.md` 的失败处理小节做静态/CSS 替代 | `mode=rule-only` / `vision-fallback` |
| run-command          | 全部                                  | 仅 static lane 可用；其余全部 Blocked                | `capability-missing:run-command` |
| data-isolation       | skill 03                              | 拒绝启动；全部写类 AC 落 Blocked                     | `isolation-not-available` |

## 三、宿主复现要点

### 3.1 GitHub Copilot Chat（**已验证 · 2026-05**）

- 模型：Claude Opus 4.7
- 能力实测：5/7（缺 browser-control、vision-judge）
- 验证 run 记录：
  - M2：`.qa-agent/run/20260522-180000/`
  - M3：`.qa-agent/run/20260522-200000/`（skill 05 Blocked、skill 06 走 rule-only 落"明显"）
  - M4：`.qa-agent/run/20260522-220000/`（9/9 BUG 检出）
- 已知坑：
  - 不支持调用桌面浏览器；需要在 VS Code 的 Browser MCP 已安装时才会变 ✅。
  - 视觉判定缺失会让 skill 06 永远封顶 70 分，请在报告中显式标注 `verdictHint`。

### 3.2 Codex (OpenAI) — ⚠️ 未亲自验证

- 预期能力：7/7（cloud 部署内置浏览器与多模态）。
- 复现步骤建议：
  1. `git clone <你的项目>`；放入 `.qa-agent/`。
  2. 在 Codex 中下发指令："读 `.qa-agent/AGENTS.md` 并执行 QA 验收"。
  3. 观察 `run/<ts>/capabilities.json` 是否 7/7。
- 待回填项：实际跑出的报告路径、检出率、与本表偏差。

### 3.3 Claude Code — ⚠️ 未亲自验证

- 预期能力：6/7（browser-control 依赖 MCP）。
- 复现步骤同 3.2；若 browser MCP 未挂载，应观察到 skill 05 整体 Blocked。

### 3.4 Cursor — ⚠️ 未亲自验证

- 预期能力：取决于所选模型（GPT-4o / Claude / Gemini）与 MCP 配置。
- 复现步骤同 3.2。

## 四、首次在新宿主跑通后回填模板

请在新宿主验证后，把下面的小节复制到 §3，并把 §一 对应列的 ⚠️ 改成 ✅：

```markdown
### 3.X <宿主名>（已验证 · YYYY-MM）

- 模型：<具体模型 / 版本>
- 能力实测：N/7
- 验证 run 记录：`.qa-agent/run/<ts>/`
- 检出率：sample-todo-app X/X、sample-api X/3、sample-cli X/3、sample-library X/3
- 已知坑：<list>
```

## 自测说明

本兼容性矩阵在以下情况需更新：
1. AGENTS.md §3 抽象能力列表增减；
2. 任一宿主完成首次跑通；
3. 任一宿主的官方能力文档发生变化（例如某宿主新增 vision-judge）。
当前仅 GitHub Copilot Chat 一格为亲自验证，其余三格欢迎贡献者补完并把 ⚠️ 改 ✅。
