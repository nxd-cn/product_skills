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

- 新增技能：建目录 → 写 `SKILL.md` frontmatter → 补 `references/` 与 `assets/` → 同步到 `~/.pi/agent/skills/`。
- 改模板后必做：JSON 可解析、内联脚本语法通过、用桩 DOM 跑一遍渲染与导出（含空数据与异常数据）。
- 版本号在 frontmatter `metadata.version`；有破坏性结构调整时递增。

## 本次变更记录

- `release-todo` 1.0：四类必答（站点 / 索引 / TSP / 菜单权限）+ 可选其他依赖；每条含回滚、环境状态、执行对象、依赖阻塞；页面带质检、按对象汇总、JSON 可回导；checklist 由 122 行压缩至 83 行。
