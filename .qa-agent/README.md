# .qa-agent/

> **QA 上下文工程包** — 让任意 AI 编码 Agent（Codex / Claude Code / Cursor / Copilot ...）秒变 QA 工程师，对你的项目执行端到端验收测试。

> 本目录**不包含可执行代码**，只是 markdown + YAML + JSON schema。所有执行能力（启动项目、操作浏览器、调 API、看截图）均由宿主 Agent 自带工具按需提供。缺什么能力就降级什么环节，绝不假装。

![status](https://img.shields.io/badge/status-v1.0--rc-blue) ![specs](https://img.shields.io/badge/spec-markdown--only-brightgreen) ![deps](https://img.shields.io/badge/runtime%20deps-0-success)

## 5 分钟快速开始

```bash
# 1. 把上下文包放到你的项目根
cp -r path/to/.qa-agent/ <your-project>/.qa-agent/

# 2.（可选）补一份 qa-agent.config.yaml
cp .qa-agent/templates/config.example.yaml qa-agent.config.yaml

# 3. 在你的宿主 Agent 中下达一句话指令
#    "读取 .qa-agent/AGENTS.md，并对本项目执行 QA 验收。"

# 4. 等待，最终报告位于：
#    .qa-agent/run/<timestamp>/qa-report.md
```

## 它会做什么

宿主 Agent 按 [AGENTS.md](./AGENTS.md) 的 7 步流程执行：

1. **理解需求**（skill 01）→ 抽取 AC（Given-When-Then）
2. **项目画像**（skill 02）→ 识别 web / api / cli / library 分支
3. **启动并隔离**（skill 03）→ 沙箱端口、临时 DB
4. **功能测试**（skill 04）→ browser / http / cli / library / static 五种 lane
5. **UI 审计**（skill 05）→ 3 视口 + 9 项 UI 状态 + 12 项 a11y
6. **AI 味检测**（skill 06）→ 规则 + 视觉双通道评分
7. **生成报告**（skill 07）→ `qa-report.md`，含全部证据、复现步骤、修复建议

## 目录结构

```
.qa-agent/
├── AGENTS.md             # 顶层入口指令（宿主 Agent 必读）
├── README.md             # 本文件
├── skills/               # 7 个阶段的 skill 指令
├── prompts/              # 可复用提示词（含 visual-judge）
├── checklists/           # ai-taste-rules / a11y / ui-states / acceptance-categories
├── templates/            # config.example.yaml / qa-report.md / ac-format.md
├── examples/             # sample-todo-app / sample-api / sample-cli / sample-library + 期望报告
├── docs/                 # compatibility.md / release-checklist.md
└── run/                  # 实际执行产物（每次执行一个 timestamp 子目录）
```

## 宿主兼容性

详见 [docs/compatibility.md](./docs/compatibility.md)。当前仅 GitHub Copilot Chat 经亲自验证（5/7 能力，缺 browser-control 与 vision-judge，相应 skill 走降级路径）。其余宿主能力为推断值，欢迎贡献者跑通后回填。

## 设计原则

1. **零运行时依赖** — 永远保持纯 markdown + YAML/JSON 形态。
2. **抽象能力优先** — skill 里只提 "browser-control"、"vision-judge"，不写"调用 Playwright"或"调用 GPT-4o"。
3. **能力缺失透明降级** — 缺什么写什么；不要在缺少视觉判定时编造打分。
4. **吃自己的狗粮** — `examples/sample-*` 是回归基线，每次大改后必须重跑。
5. **报告必须可追溯** — 每条 Fail 都有 reproSteps + evidence + suggestion + relatedFiles。

## 自测说明

`.qa-agent/` 的所有变更必须：
1. 重跑 [examples/](./examples/) 下的 sample-* 项目，检出率 ≥ 80%。
2. 通过 [docs/release-checklist.md](./docs/release-checklist.md) 七节自检。
3. 在 [Docs/04-开发路线图.md](../Docs/04-开发路线图.md) 中勾选对应 milestone item。
