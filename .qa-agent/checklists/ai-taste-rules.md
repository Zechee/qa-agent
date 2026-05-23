# Checklist: AI 味规则（ai-taste-rules）

> 把 [Docs/03-验收标准框架.md §4.5](../../Docs/03-验收标准框架.md#45-审美维度aesthetic-本项目特色) 的 10 项扣分表落地为可被脚本与 vision-judge 直接消费的规则清单。被 [skills/06-ai-taste-detection.md](../skills/06-ai-taste-detection.md) 与 [prompts/visual-judge.md](../prompts/visual-judge.md) 引用。**冲突时以 Docs/03 §4.5 为准**，本文件随其更新。

---

## 1. 评分模型

最终 AI 味指数（`aiTasteIndex`）值域 **0–100**，数值越高代表 AI 默认风越重。

```
score = ( Σ weight(hitRule) / Σ weight(applicableRule) ) × 100
```

- **分母** = 所有「适用规则」的权重之和。在完整模式（`mode=full`）下 = 18；在 rule-only 模式（`vision-judge` 缺失）下剔除 `signal=visual-only` 的规则，= **18 − 7 = 11**。
- **分子** = 命中规则的权重之和（每条规则要么命中、要么未命中，不部分计分）。
- 结果四舍五入到整数。

权重定义（与 Docs/03 §4.5 扣分对照）：

| Docs/03 §4.5 扣分 | 本文件 weight | 含义 |
|------------------|--------------|------|
| −10 | 3 | 严重视觉信号，单条即可拉高总分 |
| −8  | 2 | 显著但需要伴随其它信号 |
| −6  | 2 | 显著但需要伴随其它信号 |
| −5  | 1 | 轻微提示项 |

verdict 分段（与 [templates/config.example.yaml](../templates/config.example.yaml) 中 `audit.aiTaste.threshold` 默认值 50 对齐；可由用户覆盖）：

| 区间 | verdict |
|------|---------|
| `score < 30`  | 设计感良好 |
| `30 ≤ score < 50` | 可接受 |
| `50 ≤ score < 70` | 明显的 AI 默认风 |
| `score ≥ 70` | 严重的 AI 默认风 |

> [Docs/04-开发路线图.md §M3](../../Docs/04-开发路线图.md#m3--ui-审计--ai-味检测清单) 的判定标准（典型 AI 风样例 ≥70、Linear/Vercel 样例 ≤30）即由本模型支撑。

---

## 2. 规则 schema 与字段约定

每条规则以 YAML 块呈现，字段如下：

| 字段 | 说明 |
|------|------|
| `id` | 规则编号，形如 `AT-01`，跨版本稳定 |
| `name` | 中文短名，与 Docs/03 §4.5 表格用词一致 |
| `signal` | 信号通道：`static-grep` \| `visual-only` \| `hybrid` |
| `pattern` | 可执行的检测描述：`static-grep` 给出正则与扫描范围；`visual-only` 给出视觉判定条件；`hybrid` 两者都给 |
| `positiveExample` | 一个**会命中**的最小片段或视觉描述 |
| `negativeExample` | 一个**不应命中**的对照片段或视觉描述 |
| `weight` | 1–3，含义见 §1 |

执行约定：

- `signal=static-grep` 的规则由 skill 06 用 `read-file` + 正则扫描完成，不依赖 `vision-judge`，始终参与评分。
- `signal=visual-only` 的规则**必须**由 `vision-judge` 通过 [prompts/visual-judge.md](../prompts/visual-judge.md) 评估；`vision-judge` 缺失时这些规则在分子分母中**同步剔除**（rule-only 模式）。
- `signal=hybrid` 的规则：静态扫描命中即视为命中；静态未命中时，若 `vision-judge` 可用则交由它复判；`vision-judge` 缺失时按静态结果计分。
- `pattern` 中的扫描范围用 glob 描述，默认排除 `node_modules/**`、`.qa-agent/**`、`dist/**`、`build/**`、`.next/**`。

---

## 3. 规则清单

### AT-01 滥用紫蓝渐变

```yaml
id: AT-01
name: 滥用紫蓝渐变
signal: hybrid
weight: 3
pattern:
  static-grep:
    regex: "(linear-gradient|bg-gradient-to-[a-z]+)[^;\"'`]*?(purple|violet|indigo|fuchsia|#a855f7|#8b5cf6|#6366f1|#7c3aed|from-(purple|violet|indigo|fuchsia)-[0-9]{2,3}|via-(purple|violet|indigo|fuchsia)-[0-9]{2,3}|to-(purple|violet|indigo|fuchsia)-[0-9]{2,3})"
    scope: ["**/*.{css,scss,sass,less,html,tsx,jsx,vue,svelte,astro}"]
    hitWhen: "matches >= 1 AND 命中位置位于 hero / header / 主背景 / body 根元素"
  visual:
    判定: "首屏或 hero 区背景为蓝→紫 / 紫→粉的对角渐变，且面积占首屏 ≥ 40%"
positiveExample: |
  <section class="bg-gradient-to-br from-purple-500 via-indigo-500 to-blue-500 min-h-screen">
negativeExample: |
  <section class="bg-gradient-to-br from-emerald-50 to-white">  <!-- 品牌色，非紫蓝默认风 -->
```

### AT-02 玻璃拟态过载

```yaml
id: AT-02
name: 玻璃拟态过载
signal: static-grep
weight: 2
pattern:
  static-grep:
    regex: "(backdrop-filter\\s*:\\s*blur|backdrop-blur(-[a-z0-9]+)?)"
    scope: ["**/*.{css,scss,sass,less,tsx,jsx,vue,svelte,astro,html}"]
    hitWhen: "全仓累计 distinct 命中文件 × 命中点 ≥ 3"
positiveExample: |
  .card { backdrop-filter: blur(16px); background: rgba(255,255,255,0.6); }
  <div class="backdrop-blur-md bg-white/30">…</div>
  <nav class="backdrop-blur-xl">…</nav>
negativeExample: |
  /* 仅 1 处用于 modal 遮罩，符合常规用法 */
  .modal-mask { backdrop-filter: blur(4px); }
```

### AT-03 Emoji 堆砌

```yaml
id: AT-03
name: Emoji 堆砌
signal: hybrid
weight: 2
pattern:
  static-grep:
    regex: "[\\u{1F300}-\\u{1FAFF}\\u{2600}-\\u{27BF}\\u{1F000}-\\u{1F02F}]"
    scope: ["**/*.{tsx,jsx,vue,svelte,astro,html,md,mdx}"]
    hitWhen: "在 <h1>/<h2>/<h3>/<button>/role=heading 节点文本中，含 emoji 节点数 / 同类节点总数 > 30%"
  visual:
    判定: "首屏标题或主 CTA 按钮含 ≥ 2 个 emoji 装饰"
positiveExample: |
  <h1>🚀 Ship your idea ✨ in minutes 🎉</h1>
  <button>🔥 Get Started</button>
negativeExample: |
  <h1>Ship faster</h1>
  <button>Get started →</button>
```

### AT-04 样板文案

```yaml
id: AT-04
name: 样板文案
signal: static-grep
weight: 1
pattern:
  static-grep:
    regex: "Powered by AI|Built with AI|Made with ❤️ by AI|🚀 Get [Ss]tarted|✨ Try it|Supercharge your"
    scope: ["**/*.{tsx,jsx,vue,svelte,astro,html,md,mdx}"]
    hitWhen: "matches >= 1"
positiveExample: |
  <p class="hero-tag">✨ Powered by AI — 🚀 Get Started</p>
negativeExample: |
  <p class="hero-tag">An opinionated task manager for small teams.</p>
```

### AT-05 单调字体层级

```yaml
id: AT-05
name: 单调字体层级
signal: hybrid
weight: 1
pattern:
  static-grep:
    regex: "font-size\\s*:\\s*[^;]+|text-(xs|sm|base|lg|xl|2xl|3xl|4xl|5xl|6xl|7xl)\\b|font-(thin|extralight|light|normal|medium|semibold|bold|extrabold|black)\\b"
    scope: ["**/*.{css,scss,sass,less,tsx,jsx,vue,svelte,astro,html}"]
    hitWhen: "全仓 distinct font-size 取值 ≤ 1，或 distinct font-weight 取值 ≤ 2"
  visual:
    判定: "首屏标题、正文、辅助文字层级感不明显，几乎所有文字字号相同"
positiveExample: |
  body { font-size: 16px; font-weight: 400; }
  h1, h2, h3 { font-size: 16px; font-weight: 700; }   /* 仅 1 个字号、2 个字重 */
negativeExample: |
  h1 { font-size: 48px; font-weight: 700; }
  h2 { font-size: 28px; font-weight: 600; }
  body { font-size: 16px; font-weight: 400; }
  small { font-size: 12px; font-weight: 500; }
```

### AT-06 居中卡片堆叠

```yaml
id: AT-06
name: 居中卡片堆叠
signal: visual-only
weight: 3
pattern:
  visual:
    判定: "首页（或被审计的主路由首屏）全部 section 均为「水平居中 + 等宽卡片 + 圆角 + 阴影」组合，缺乏非对称 / 全宽 / 错位等版式变化；典型表现为「Hero 卡片 → 三栏卡片 → CTA 卡片」垂直堆叠"
positiveExample: "Hero 卡居中、三栏 feature 卡居中、testimonial 卡居中、CTA 卡居中，全屏无任何全宽或非对称布局"
negativeExample: "Hero 全宽 + 左侧文字右侧插图、feature 区交错布局、testimonial 区横滑、CTA 全宽彩色背景"
```

### AT-07 配色不和谐

```yaml
id: AT-07
name: 配色不和谐
signal: visual-only
weight: 2
pattern:
  visual:
    判定: "主色与强调色对比度不足（看上去糊在一起），或同屏出现 ≥ 4 种高饱和色（饱和度 > 70%）；也包括同时使用对立色相（红 + 绿、紫 + 黄）但无中性色调和"
positiveExample: "首屏同时出现高饱和的紫、红、黄、绿、青，无明确主次"
negativeExample: "1 个主色 + 1 个强调色 + 中性灰阶，主色与强调色对比度 ≥ 3:1"
```

### AT-08 间距/对齐混乱

```yaml
id: AT-08
name: 间距/对齐混乱
signal: visual-only
weight: 2
pattern:
  visual:
    判定: "相邻区块的水平基线 / 左右边距未对齐到统一栅格；卡片内部 padding 看起来是随机值；元素之间间距既不成倍数也不一致"
positiveExample: "Hero 内边距 24px、下一 section 内边距 37px、第三 section 内边距 52px，左右留白也各不相同"
negativeExample: "所有 section 采用 8 的倍数间距（8/16/24/32/48），左右留白统一到栅格"
```

### AT-09 占位图未替换

```yaml
id: AT-09
name: 占位图未替换
signal: static-grep
weight: 1
pattern:
  static-grep:
    regex: "placeholder\\.com|via\\.placeholder\\.com|images\\.unsplash\\.com/photo-|picsum\\.photos|dummyimage\\.com|placehold\\.co|placekitten\\.com"
    scope: ["**/*.{tsx,jsx,vue,svelte,astro,html,md,mdx,css,scss,json}"]
    hitWhen: "matches >= 1"
positiveExample: |
  <img src="https://images.unsplash.com/photo-1517694712202-14dd9538aa97" alt="" />
  <img src="https://placehold.co/600x400" />
negativeExample: |
  <img src="/assets/team-photo.jpg" alt="Founding team in 2024" />
```

### AT-10 默认 Tailwind 风

```yaml
id: AT-10
name: 默认 Tailwind 风
signal: hybrid
weight: 1
pattern:
  static-grep:
    regex: "module\\.exports\\s*=|export\\s+default\\s*\\{"
    scope: ["tailwind.config.{js,ts,cjs,mjs}"]
    hitWhen: "存在 tailwind.config.* 但其中不存在 `theme.extend.colors` 字段，或该字段为空对象；或仓库根无 tailwind.config.* 但 package.json 依赖 tailwindcss"
  visual:
    判定: "页面主色与强调色与 Tailwind 默认 `blue-500 / indigo-500 / slate-*` 完全一致，无定制品牌色"
positiveExample: |
  // tailwind.config.ts
  export default { content: ["./src/**/*.{ts,tsx}"], theme: { extend: {} }, plugins: [] }
negativeExample: |
  // tailwind.config.ts
  export default {
    theme: { extend: { colors: { brand: { 50: "#…", 500: "#1B73E8", 900: "#…" } } } }
  }
```

---

## 4. 与 Docs/03 §4.5 的映射

| 本文件 id | Docs/03 §4.5 检测项 | Docs/03 扣分 | 本文件 weight | signal |
|----------|-------------------|------------|--------------|--------|
| AT-01 | 滥用紫蓝渐变 | −10 | 3 | hybrid |
| AT-02 | 玻璃拟态过载 | −8  | 2 | static-grep |
| AT-03 | Emoji 堆砌   | −8  | 2 | hybrid |
| AT-04 | 样板文案     | −5  | 1 | static-grep |
| AT-05 | 单调字体层级 | −5  | 1 | hybrid |
| AT-06 | 居中卡片堆叠 | −10 | 3 | visual-only |
| AT-07 | 配色不和谐   | −8  | 2 | visual-only |
| AT-08 | 间距/对齐混乱 | −6  | 2 | visual-only |
| AT-09 | 占位图未替换 | −5  | 1 | static-grep |
| AT-10 | 默认 Tailwind 风 | −5 | 1 | hybrid |

权重合计：`Σ weight = 18`；`visual-only` 权重合计 = 3 + 2 + 2 = **7**，rule-only 模式下分母 = **11**。
