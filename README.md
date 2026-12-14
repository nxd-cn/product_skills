# 技能书

个人 Pi 技能集合。每个技能是一个目录 + `SKILL.md`；`~/.pi/agent/skills/` 下是生效副本，本目录是源与导航。

## 技能一览

| 技能 | 解决什么 | 何时触发 | 产物 |
|---|---|---|---|
| `requirement-breakdown` | 把需求拆成项目调整点（功能点），标影响面与验收标准 | 「拆需求」「需求要做哪些改动」 | 单页 HTML（分组表 + 验收项可勾 + 八项自检，可导出 JSON） |
| `scope-guard` | 建立改动边界，只改范围内内容，歧义先问，交付前 git 对账 | 需要改代码时自动生效 | 无（约束流程） |
| `code-acceptance` | 六维验收：人眼审查 / 单测 / 静态扫描 / 安全 / 可观测性 / 历史数据 | 「验收一下」「提交前检查」 | 单页 HTML 验收报告（结论自动推导 + 状态可跟踪，只报告不改码） |
| `api-testing` | 从代码还原接口契约，出可执行用例并跑 | 「测一下这个接口」「出接口用例」 | 用例 + 执行报告 + 进度 HTML |
| `release-todo` | 上线待办：站点 / 索引 / TSP / 菜单权限 / 其他依赖 + 回滚与冒烟 | 「整理上线待办」「发布前要配什么」 | 可勾选、可质检、可回导的 HTML |

## 怎么用

- **显式调用**：`/skill:release-todo`，后面可以直接跟需求，如 `/skill:release-todo 整理未提交改动的上线待办`。
- **隐式触发**：说出上表「何时触发」里的话，按需加载。
- **串起来用**：`requirement-breakdown`（拆点）→ `scope-guard`（按范围改）→ `code-acceptance`（验收）→ `api-testing`（接口验证）→ `release-todo`（上线待办）。

## 目录约定

```
<skill>/
├── SKILL.md            入口：frontmatter(name / description / metadata.version) + 主流程 + DoD
├── references/         细则：checklist（逐项清单）、commands（命令）、templates（模板与 schema）
└── assets/             可直接套用的模板（单页 HTML 等）
```

- `description` 决定是否被加载：写清「做什么 + 何时用 + 何时不用」，并指明相邻技能的边界。
- `references/` 只放流程里需要「查」的内容，主流程保持可顺序执行。
- `assets/` 的 HTML 模板只替换内嵌 JSON，不改结构与脚本。

## 维护

- 新增技能：建目录 → 写 `SKILL.md` frontmatter → 补 `references/` 与 `assets/` → 跑 `./sync.sh`。
- 同步到各 agent：改完源目录直接跑 `./sync.sh`（全部）或 `./sync.sh release-todo`（单个），脚本会 rsync 并逐目标 `diff -rq` 校验。

```bash
./sync.sh                                 # 全部技能 → 全部目标
./sync.sh release-todo                    # 只同步一个技能
./sync.sh release-todo api-testing        # 多个技能
./sync.sh release-todo --to ~/.claude/skills   # 只同步到指定目录（可重复）
```

同步目标（目录不存在会跳过）：

| 目标 | 用途 |
|---|---|
| `~/.pi/agent/skills` | pi / 本 harness |
| `~/.claude/skills` | Claude Code |
| `~/.codex/skills` | Codex CLI |
| `~/.cursor/skills` | Cursor |
| `~/.config/opencode/skills` | opencode |
| `~/.joycode/skills` | JoyCode |
| `~/.joyit/skills` | JoyIt |

（`~/.grok/bundled/skills`、`~/.joyclaw/apps/*/skills` 是宿主自带的，`~/项目/skills` 是项目级技能，都不在同步范围内。）

- 改模板后必做：JSON 可解析、内联脚本语法通过、用桩 DOM 跑一遍渲染与导出（含空数据与异常数据）。
  现成做法（无需装依赖，用本机 Chrome headless 真渲染 + 抓错误）：
  ```bash
  # 1. 语法：JSON 能解析 + 内联脚本能 new Function 通过
  node -e 'const fs=require("fs");const h=fs.readFileSync("<skill>/assets/template.html","utf8");
    JSON.parse(h.match(/id="data" type="application\/json">([\s\S]*?)<\/script>/)[1]);
    new Function([...h.matchAll(/<script>([\s\S]*?)<\/script>/g)].pop()[1]);console.log("ok")'
  # 2. 渲染：替换内嵌 JSON 造 fixture（正常 / 空数据 / 缺字段），再抓 DOM 与控制台
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --no-sandbox \
    --enable-logging=stderr --log-level=0 --virtual-time-budget=3000 \
    --dump-dom "file:///abs/path/fixture.html" > dom.html 2> err.log
  grep -iE 'uncaught|typeerror|referenceerror' err.log   # 必须为空
  ```
  交互也要跑：在 fixture 末尾追加一段脚本模拟点击（结论循环 / 展开 / 筛选 / 搜索 / 导出），把断言结果写进一个 `<div id="RESULT">`，再用 `--dump-dom` 抓回来检查。
- 版本号在 frontmatter `metadata.version`；有破坏性结构调整时递增。

## 本次变更记录

- `scope-guard` 1.1：把「只改范围内」从口号变成**可执行的核对**——新增第 4 步「边界对账」（`git status` + `git diff` + 并上未跟踪文件求差集，差集逐项归因、`-w` 抓缩进类纯空白改动，`未披露改动 = 0` 才能交付），交付报告增加**变更对账表**；「小改动 / 大改动」改为**量化阀值表**（文件数 / diff 行数 / 触碰面 / 歧义，有疑问一律按大改动）；区分「只读调查免费」与「有副作用的调查要声明」；补充用户豁免提问时的**最小可行解读**（假设必须能被推翻）；新增**范围台账**模板供多轮任务跨轮不漂移；新增**与其他技能的衔接**（上游清单即范围契约）；审查类任务被要求「直接修」时只修列出的项。验证时发现两个真实坑并已写进技能：`git diff -w` 不忽略整行增删（多一个空行仍会显示），`git diff --name-only` 看不到未跟踪文件。

- `requirement-breakdown` 5.2：容器重做（对齐另外三个技能的版面）——从卡片流改成**按 group 分组的表**（未填 group 自动合成一组，组头带已确认 / 待确认 / 需调整与进度条），一行显示「状态格 / 编号 / 名称 / 类型 / 行内验收下拉 / 标记数」，副行直接给第一个落点 `target → action`；**需调整自动置顶**成可折叠黄块（等用户澄清的置顶），副行展示落点免去逐条展开；**验收标准可逐条勾选**并带 `x / y` 进度，盖章到导出的 JSON（`acceptanceChecked`）与 Markdown；新增**标记汇总**（待确认 / 风险 / 兼容，点即筛选）、**依赖顺序**（拓扑排序，成环直接置红）、**八项自检**（与 SKILL 第 3 步一一对应，编号重复 / 缺落点 / 缺验收标准 / 依赖成环为阻塞）；影响六项的「未确认」统一标黄并计入侧栏计数；补上原本缺失的 DoD 与会话内交接要求；生成后**自动在浏览器打开**。

- `code-acceptance` 1.1：从「只在对话里贴 Markdown」改成**单页 HTML 报告 + 会话内短摘要**——顶部**结论横幅由问题级别自动推导**（未闭环阻塞→不通过 / 未闭环严重→有条件通过 / 关键维度未验证→不得给通过），一行 KPI 点数字即筛选，清单**按六维分组成表**（组头带结论胶囊与进度条，空维度也占位，六维不漏），**未闭环阻塞自动置顶**成可折叠红块；每条问题一行（状态 / 编号 / 标题 / 级别 / 位置），点开看证据并可**直接改状态、位置、备注**（待处理→修复中→已修，接受风险 / 误报在详情里选，阻塞项不允许接受风险）；侧栏闭环进度环 + 六维结论（点即筛选）+ 未闭环阻塞清单（点即跳转）+ **自检**（六维不全 / 缺证据 / 级别非法 / 接受风险无理由 / 手填结论与推导冲突）+ 未验证 / 人工确认 / 范围外；补**级别判据表**避免同级问题忽高忽低，导出 JSON 带 `closed` / `verdict` 可回导整改；生成后**自动在浏览器打开**。

- `api-testing` 1.1：解决「用例一多读不下去」——清单从卡片流改成**按接口分组表**（组头粘性，一行显示结论格 / 编号 / 标题 / 类型 / 优先级 / 耗时），**失败 / 阻塞自动置顶**成可折叠红块，结论格一点即循环「未执行 → 通过 → 失败 → 阻塞」且行不跳走；顶部 KPI 点数字即筛选，工具栏收成「筛选 / 更多」两个下拉；右侧栏改为进度环 + 通过率 + 耗时、身份打码可复制、接口进度点即筛选、失败清单点即跳转高亮、新增**质检**（缺请求 / 缺期望 / 已执行无耗时无证据 / 失败无说明会被点名）；行内详情可直接编辑实际 / 耗时 / 证据 / 备注并自动保存；生成后**自动在浏览器打开**（无 GUI 给 `file://` 路径）。

- `release-todo` 1.0：四类必答（站点 / 索引 / TSP / 菜单权限）+ 可选其他依赖；每条含回滚、环境状态、执行对象、依赖阻塞；页面带质检、按对象汇总、JSON 可回导；checklist 由 122 行压缩至 83 行。
- `release-todo` 1.1：页面重做——双栏（清单 + 粘性侧栏）、顶部 KPI 点数字即筛选、每条一行概览点开看详情、环境进度环与图例、阻塞自动推导；生成后在浏览器**自动打开**（无 GUI 时给 `file://` 路径）；新增 `sync.sh` 统一同步到 7 个 agent。
- `release-todo` 1.2：解决「条目一多读不下去」——清单从卡片流改成**分组表**（组头粘性 + 一行 32px + 列对齐），未完成 P0 自动置顶成红色区块，默认隐藏已完成 + 紧凑密度，级别用行左侧色条表达而不是彩色徽标，工具栏压到 2 行（状态/owner/环境收进「筛选」），右侧栏面板可折叠 + 专注模式，刚标记完成的行留在原地不闪走。
