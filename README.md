# QA-Agent

**上下文工程包形态的自动化 QA 智能体** —— 适配 Codex / Claude Code / GitHub Copilot Chat 等任意宿主，不带任何运行时依赖。

## 快速安装

在你想测试的 web 项目根目录运行：

```bash
curl -fsSL https://raw.githubusercontent.com/Zechee/qa-agent/main/install.sh | bash
```

这会把 `.qa-agent/` 目录释放到当前项目里，并自动把 `.qa-agent/run/` 加入 `.gitignore`。

### 锁版本

```bash
QA_AGENT_REF=v1.1 curl -fsSL https://raw.githubusercontent.com/Zechee/qa-agent/main/install.sh | bash
```

### 覆盖已有安装

```bash
QA_AGENT_FORCE=1 curl -fsSL https://raw.githubusercontent.com/Zechee/qa-agent/main/install.sh | bash
```

## 使用

安装后在 Codex / Claude Code / Copilot Chat 里说一句：

```
请按 .qa-agent/AGENTS.md 对当前项目做完整 QA。
需求来源：Docs/PRD.md
模式：M3
```

智能体会自动依次跑 7 个 skill：

1. **skill 01** 抽需求 → `acceptance-criteria.json`
2. **skill 02** 探能力 → `capabilities.json`（含强制 `tool_search` 探测）
3. **skill 03** 启动项目 → `launch.json`
4. **skill 04** 跑功能测试 → `results/_summary.json`
5. **skill 05** UI 审计 → `ui-audit.json`
6. **skill 06** AI 味检测 → `ai-taste.json`
7. **skill 07** 出报告 → `qa-report.md`（+ Fail 时 `FAIL_REASONS.md`）

产物全部落在 `.qa-agent/run/<timestamp>/`。

## 三种模式

| 模式 | 跑哪些 skill | 用途 |
|------|-------------|------|
| `M1` | 01 | 还没写代码，先验证 PRD 是否可测 |
| `M2` | 01 → 04 | 已实现功能，只关心通过率（CI 推荐） |
| `M3` | 01 → 07 | 上线前完整审计 |

## 宿主能力差异

| 能力 | Copilot Chat | Codex CLI | Claude Code |
|------|:-:|:-:|:-:|
| browser-control | 需 `tool_search:browser` 显式加载 | 默认 Playwright | 默认 |
| vision-judge | 无（AI 味分封顶 70） | 有 | 有 |
| run-command | ✓ | ✓ | ✓ |

详见 [.qa-agent/docs/compatibility.md](.qa-agent/docs/compatibility.md)。

## 设计文档

- [Docs/00-项目概述.md](Docs/00-项目概述.md)
- [Docs/01-产品需求文档.md](Docs/01-产品需求文档.md)
- [Docs/02-技术架构.md](Docs/02-技术架构.md)
- [Docs/03-验收标准框架.md](Docs/03-验收标准框架.md)
- [Docs/04-开发路线图.md](Docs/04-开发路线图.md)
- [Docs/06-v1.0-release-report.md](Docs/06-v1.0-release-report.md)

## 版本

- **v1.1**（2026-05-22）—— 加入强制 `tool_search` 能力探测协议；浏览器类 AC 仅静态证据时上限为 `NeedsConfirmation`；Fail 必须 ≥ 1 项运行时证据。
- **v1.0**（2026-05-20）—— 首发。

## License

MIT
