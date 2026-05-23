# Checklist: 验收维度（acceptance-categories）

> 把 [Docs/03-验收标准框架.md §4](../../Docs/03-验收标准框架.md#4-测试维度清单) 的 4 个维度落地为可逐条对照的检查项。被 [skills/04-functional-testing.md](../skills/04-functional-testing.md) 引用：在生成 / 校对 AC 时，至少要覆盖与项目类型相关的"基础项"。M2 阶段重点是 functional 维度；ui / a11y / ux 维度的检查项由 M3 的 skill 05 接手，但本清单已先行列出。

---

## 使用方式

- 每条检查项有 `id`、`category`、`appliesTo`（项目类型）、`testMethod`、`typicalEvidence`。
- skill 04 在执行前，先比对当前 `ac-list.json` 是否覆盖了适用维度的所有 **`基础`** 项；缺失则在 `state.json.warnings[]` 追加 `coverage-gap:<id>`，并在最终报告 §9 Meta 透传。
- 用户可在 `qa-agent.config.yaml.audit.skipCategories[]` 关闭某些维度。

---

## 1. Functional（功能）

| id | 名称 | 基础? | 适用 | testMethod | 典型证据 |
|----|------|------|------|----------|---------|
| F-01 | 核心业务流程端到端可走通 | ✅ | web-* / api / cli | browser / http / cli | screenshot, http-trace |
| F-02 | CRUD 正确性（新增 / 读取 / 修改 / 删除） | ✅ | web-* / api | browser / http | http-trace, dom-snapshot |
| F-03 | 表单输入校验（空值 / 超长 / 非法字符） | ✅ | web-fullstack / web-frontend | browser / http | http-trace, screenshot |
| F-04 | 权限控制（未登录 / 普通用户 / 管理员） | ✅ | web-* / api | http | http-trace |
| F-05 | 错误处理（4xx / 5xx / 网络断开） | ✅ | web-* / api | http / browser | http-trace, console-log |
| F-06 | 数据持久化（刷新 / 重登后状态保留） | ✅ | web-fullstack / web-frontend | browser | screenshot, dom-snapshot |
| F-07 | 并发安全（同账号多设备同时操作） |  | web-fullstack / api | http | http-trace |
| F-08 | 跨用户数据隔离（横向越权） | ✅ | web-fullstack / api | http | http-trace |

## 2. UI（界面）

| id | 名称 | 基础? | 适用 | testMethod | 典型证据 |
|----|------|------|------|----------|---------|
| U-01 | 关键页面在 375 / 768 / 1440 视口不破版 | ✅ | web-frontend / web-fullstack | browser | screenshot |
| U-02 | 加载态完整（spinner / skeleton） | ✅ | web-frontend / web-fullstack | browser | screenshot |
| U-03 | 空态有引导（"暂无数据" + CTA） | ✅ | web-frontend / web-fullstack | browser | screenshot |
| U-04 | 错误态友好（不暴露堆栈） | ✅ | web-frontend / web-fullstack | browser | screenshot, console-log |
| U-05 | 按钮 / 链接有可见交互反馈 |  | web-frontend / web-fullstack | browser | screenshot |
| U-06 | 文案无错别字 / 占位符（`Lorem ipsum`、`TODO`、`xxx`） | ✅ | web-frontend / web-fullstack | static / browser | file-locator, dom-snapshot |
| U-07 | 暗 / 亮色模式切换正常（若声明支持） |  | web-frontend / web-fullstack | browser | screenshot |

## 3. A11y（可访问性）

| id | 名称 | 基础? | 适用 | testMethod | 典型证据 |
|----|------|------|------|----------|---------|
| A-01 | 图片有 `alt` 属性 | ✅ | web-* | static / browser | file-locator |
| A-02 | 表单控件有 `<label>` 或 `aria-label` | ✅ | web-frontend / web-fullstack | browser | dom-snapshot |
| A-03 | 颜色对比度达 WCAG AA | ✅ | web-frontend / web-fullstack | browser | screenshot |
| A-04 | Tab 键可达所有交互元素 | ✅ | web-frontend / web-fullstack | browser | dom-snapshot |
| A-05 | 主要交互区有 ARIA 角色 |  | web-frontend / web-fullstack | static / browser | dom-snapshot |
| A-06 | 错误提示用 `aria-live` 或 `role=alert` 暴露 |  | web-frontend / web-fullstack | browser | dom-snapshot |

## 4. UX（体验）

| id | 名称 | 基础? | 适用 | testMethod | 典型证据 |
|----|------|------|------|----------|---------|
| X-01 | 首屏渲染 < 3 秒（本地） |  | web-frontend / web-fullstack | browser | console-log |
| X-02 | 操作反馈 < 200ms 或有 loading 提示 |  | web-frontend / web-fullstack | browser | screenshot |
| X-03 | 错误信息对用户友好（非堆栈 / 错误码） | ✅ | web-* | browser / http | screenshot, http-trace |
| X-04 | 不需要的弹窗 / 通知不骚扰 |  | web-frontend / web-fullstack | browser | screenshot |
| X-05 | 关键操作有撤销 / 二次确认 |  | web-frontend / web-fullstack | browser | screenshot |
| X-06 | 已完成 / 进行中的状态可视化 |  | web-frontend / web-fullstack | browser | screenshot |

## 5. Non-functional / Security（隐式）

| id | 名称 | 基础? | 适用 | testMethod | 典型证据 |
|----|------|------|------|----------|---------|
| S-01 | 密码以安全哈希存储（bcrypt / argon2 / scrypt） | ✅ | web-fullstack / web-backend / api | static | file-locator |
| S-02 | 会话 cookie 含 `HttpOnly` 与 `SameSite` |  | web-fullstack / web-backend | http | http-trace |
| S-03 | 关键接口防 CSRF（同源 / token） |  | web-fullstack / web-backend | http | http-trace |
| S-04 | 不暴露 SQL / 异常堆栈给客户端 |  | web-fullstack / web-backend | http | http-trace |
| S-05 | 测试与生产数据隔离 | ✅ | 全部 | static | file-locator |

---

## 与 AC schema 的映射

- 每条检查项对应到 `ac-list.json` 中至少 1 条 AC，建议在 AC 的 `notes` 写 `category-id: F-04` 便于 skill 04 追踪覆盖率。
- skill 01 在生成 AC 时，如果发现 README/PRD 中有功能描述但本清单的 `基础` 项未被覆盖，应主动补 AC（隐式需求）。
