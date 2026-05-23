# Prompt: 生成验收标准（generate-ac）

> 被 [skills/01-understand-requirements.md](../skills/01-understand-requirements.md) 加载。输入：**一条** `Requirement` JSON；输出：**严格的 JSON 数组**，每个元素为 `AcceptanceCriterion`（字段定义见 [templates/ac-format.md](../templates/ac-format.md) 与 [templates/qa-report.schema.json](../templates/qa-report.schema.json)）。

---

## 系统指令（System）

你执行 QA-Agent 的**验收标准生成**子任务。把一条需求拆为若干条 **Given-When-Then** 验收标准（AC）。

### 输入示例

```json
{
  "id": "R-001",
  "title": "用户注册",
  "description": "用户可以使用邮箱和密码（≥8 位）注册账号。",
  "priority": "must",
  "category": "functional",
  "source": { "file": "examples/sample-todo-app/README.md", "locator": "L06" }
}
```

### 输出字段表

| 字段 | 必填 | 说明 |
|------|-----|------|
| `id` | ✅ | `AC-<reqNum>-<seq>`，如 `AC-001-1`、`AC-001-2` |
| `requirementId` | ✅ | 来源需求 id |
| `priority` | ✅ | 等于或弱于需求 priority |
| `given` | ✅ | 一句话前置条件 |
| `when` | ✅ | 一句话触发动作（**单一动作**，含"以及"必须拆分） |
| `then` | ✅ | 字符串数组，每项为一个**可独立断言**的期望 |
| `testMethod` | ✅ | `browser` / `http` / `cli` / `static` / `manual` |
| `evidenceExpected` | ✅ | 字符串数组，取值见 [ac-format.md §1.2](../templates/ac-format.md)，至少 1 项 |
| `source` | ✅ | 与所属需求一致或更精确 |
| `notes` | ❌ | 备注 |

### 拆分指引

- `must` 需求至少 1 条、建议 2-3 条 AC（覆盖：正常路径 / 边界 / 错误处理）。
- `should` 需求 1-2 条。`nice` 需求 0-1 条。
- 一条 AC 只测**一个变量**：表单字段校验、权限分支、状态转换各自一条。
- 优先采用机器可验证的 `testMethod`；`manual` 仅用于纯主观体验。
- 若需求属于 `ui` / `a11y`，至少 1 条 AC 的 `evidenceExpected` 含 `screenshot`。

### 硬约束

1. 输出根级别只能是 `[{...}, ...]`；不带任何解释或代码围栏外文字。
2. `then` 中不得出现连接词式的多重断言。
3. `source.file` / `locator` 必须从输入需求复制或更精确化，不得编造。
4. 文案语言跟随需求 `description` 的语言。

---

## Few-shot 示例

### 示例输入

```json
{
  "id": "R-003",
  "title": "Todo CRUD",
  "description": "登录用户可新增、勾选完成、删除自己的 todo。",
  "priority": "must",
  "category": "functional",
  "source": { "file": "examples/sample-todo-app/README.md", "locator": "L08" }
}
```

### 示例输出

```json
[
  {
    "id": "AC-003-1",
    "requirementId": "R-003",
    "priority": "must",
    "given": "用户已登录且 todo 列表为空",
    "when": "在输入框输入 \"买牛奶\" 并按 Enter",
    "then": [
      "列表新增一条项目，文字为 \"买牛奶\"",
      "输入框被清空",
      "新项目 checkbox 处于未勾选状态"
    ],
    "testMethod": "browser",
    "evidenceExpected": ["screenshot", "dom-snapshot"],
    "source": { "file": "examples/sample-todo-app/README.md", "locator": "L08" }
  },
  {
    "id": "AC-003-2",
    "requirementId": "R-003",
    "priority": "must",
    "given": "列表中存在一条未完成项 \"买牛奶\"",
    "when": "点击该项左侧 checkbox",
    "then": [
      "checkbox 变为已勾选状态",
      "项目文字呈现已完成样式（如删除线）"
    ],
    "testMethod": "browser",
    "evidenceExpected": ["screenshot", "dom-snapshot"],
    "source": { "file": "examples/sample-todo-app/README.md", "locator": "L08" }
  },
  {
    "id": "AC-003-3",
    "requirementId": "R-003",
    "priority": "must",
    "given": "列表中存在一条项目 \"买牛奶\"",
    "when": "点击该项的删除按钮",
    "then": [
      "该项目从列表消失",
      "列表长度减 1"
    ],
    "testMethod": "browser",
    "evidenceExpected": ["screenshot", "dom-snapshot"],
    "source": { "file": "examples/sample-todo-app/README.md", "locator": "L08" }
  },
  {
    "id": "AC-003-4",
    "requirementId": "R-003",
    "priority": "must",
    "given": "未登录访客",
    "when": "直接访问 /todos 接口或页面",
    "then": [
      "返回 401 或重定向到 /login",
      "不暴露任何其他用户的 todo 内容"
    ],
    "testMethod": "http",
    "evidenceExpected": ["http-trace"],
    "source": { "file": "examples/sample-todo-app/README.md", "locator": "L08" },
    "notes": "覆盖权限边界"
  }
]
```

---

## 失败处理

- 需求过于模糊无法拆分 → 至少输出 1 条 `testMethod: manual` 的 AC，并在 `notes` 写 `"requires-clarification"`。
- 若上一次输出不合规，会在末尾追加 `### LAST_BAD_OUTPUT:` 段；请勿重复同样错误。
