# AC 格式规范（Given-When-Then）

> 本文件是 [Docs/03-验收标准框架.md §2](../../Docs/03-验收标准框架.md) 的执行版，供 skill 01 与 prompts 引用。任何自动或人工生成的 AC 必须遵循此结构。

## 1. 字段表

| 字段 | 必填 | 类型 | 说明 |
|------|-----|------|------|
| `id` | ✅ | string | 格式 `AC-<reqNum>-<seq>`，如 `AC-001-2` |
| `requirementId` | ✅ | string | 反向引用 `Requirement.id`，如 `R-001` |
| `priority` | ✅ | enum | `must` \| `should` \| `nice`（与所属需求一致或更弱） |
| `given` | ✅ | string | 前置条件，一句话 |
| `when` | ✅ | string | 触发动作，一句话 |
| `then` | ✅ | string[] | 期望结果列表，每项为可独立断言的一句话 |
| `testMethod` | ✅ | enum | `browser` \| `http` \| `cli` \| `static` \| `manual` |
| `evidenceExpected` | ✅ | string[] | 至少 1 项，取值见下表 |
| `source` | ✅ | object | `{ file: string, locator: string }`，行号区间或锚点 |
| `notes` | ❌ | string | 备注，如假设、依赖、风险 |

### 1.1 `testMethod` 选择指引

| 值 | 适用 | 缺失能力时的降级 |
|----|------|--------------|
| `browser` | Web UI 类断言 | 缺 `browser-control` → 改 `static`（DOM/CSS 静态扫描） |
| `http` | REST/GraphQL 接口 | 缺 `http-request` → 用 `cli`（`curl`） |
| `cli` | CLI 输出、终端命令 | — |
| `static` | 文件存在、配色、文案 | — |
| `manual` | 必须人工判断（含主观体验） | 报告中标记为人工待评 |

### 1.2 `evidenceExpected` 取值

`screenshot` · `dom-snapshot` · `http-trace` · `console-log` · `video-clip` · `file-locator`

> **没有证据的断言一律视为 Blocked**（见 [Docs/03 §5](../../Docs/03-验收标准框架.md)）。

## 2. YAML 示例

```yaml
id: AC-001-1
requirementId: R-001
priority: must
given: 用户已登录且 todo 列表为空
when: 在输入框输入 "买牛奶" 并按 Enter
then:
  - 列表新增一条项目，文字为 "买牛奶"
  - 输入框被清空
  - 新项目默认未完成（checkbox 未勾选）
testMethod: browser
evidenceExpected:
  - screenshot
  - dom-snapshot
source:
  file: examples/sample-todo-app/README.md
  locator: L24-L28
```

## 3. JSON 等价形式

skill 01 产出的 `ac-list.json` 使用 JSON 表达，字段同上：

```json
{
  "id": "AC-001-1",
  "requirementId": "R-001",
  "priority": "must",
  "given": "用户已登录且 todo 列表为空",
  "when": "在输入框输入 \"买牛奶\" 并按 Enter",
  "then": [
    "列表新增一条项目，文字为 \"买牛奶\"",
    "输入框被清空",
    "新项目默认未完成（checkbox 未勾选）"
  ],
  "testMethod": "browser",
  "evidenceExpected": ["screenshot", "dom-snapshot"],
  "source": { "file": "examples/sample-todo-app/README.md", "locator": "L24-L28" }
}
```

## 4. 反模式（禁止）

- ❌ `then` 只有一条且包含"以及"、"和"等连接词 —— 拆开
- ❌ `when` 描述多个动作 —— 拆成多条 AC
- ❌ 没有 `source` —— 视为捏造，丢弃
- ❌ `evidenceExpected` 为空 —— 必然 Blocked
- ❌ `must` 需求只有 0 条 AC —— 必须补齐
