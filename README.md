# 技能书

个人 Pi 技能集合。每个技能是一个目录 + `SKILL.md`；`~/.pi/agent/skills/` 下是生效副本，本目录是源与导航。

## 技能一览

| 技能 | 解决什么 | 何时触发 | 产物 |
|---|---|---|---|
| `requirement-breakdown` | 把需求拆成项目调整点（功能点），标影响面与验收标准 | 「拆需求」「需求要做哪些改动」 | 可勾选、可导出 JSON 的 HTML |
| `scope-guard` | 建立改动边界，只改范围内内容，歧义先问 | 需要改代码时自动生效 | 无（约束流程） |
| `code-acceptance` | 六维验收：人眼审查 / 单测 / 静态扫描 / 安全 / 可观测性 / 历史数据 | 「验收一下」「提交前检查」 | 验收报告（只报告不改码） |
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
- 版本号在 frontmatter `metadata.version`；有破坏性结构调整时递增。

## 本次变更记录

- `release-todo` 1.0：四类必答（站点 / 索引 / TSP / 菜单权限）+ 可选其他依赖；每条含回滚、环境状态、执行对象、依赖阻塞；页面带质检、按对象汇总、JSON 可回导；checklist 由 122 行压缩至 83 行。
- `release-todo` 1.1：页面重做——双栏（清单 + 粘性侧栏）、顶部 KPI 点数字即筛选、每条一行概览点开看详情、环境进度环与图例、阻塞自动推导；生成后在浏览器**自动打开**（无 GUI 时给 `file://` 路径）；新增 `sync.sh` 统一同步到 7 个 agent。
- `release-todo` 1.2：解决「条目一多读不下去」——清单从卡片流改成**分组表**（组头粘性 + 一行 32px + 列对齐），未完成 P0 自动置顶成红色区块，默认隐藏已完成 + 紧凑密度，级别用行左侧色条表达而不是彩色徽标，工具栏压到 2 行（状态/owner/环境收进「筛选」），右侧栏面板可折叠 + 专注模式，刚标记完成的行留在原地不闪走。
