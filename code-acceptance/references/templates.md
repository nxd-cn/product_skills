# 验收报告模板与数据 schema

产物有两条路径：**HTML（主产物，默认）** 和 **Markdown（备用，用户明确只要文本时）**。
HTML 用的是 `assets/template.html`，只替换内嵌 JSON；Markdown 模板见本文末。

## 1. HTML 数据 schema

整体替换 `<script id="data" type="application/json">` 里的 JSON。字段名不要改，页面依赖它们。

```json
{
  "meta": {
    "title": "订单模块改动验收",
    "source": "默认未提交",
    "branch": "feature/order-size-check",
    "commit": "a1b2c3d",
    "files": 12,
    "added": 340,
    "removed": 88,
    "date": "2025-03-14",
    "author": "",
    "intent": "补上订单列表 size 上限校验，修复跨租户读取问题",
    "note": "默认只出报告，不改代码",
    "overall": ""
  },
  "dims": [
    {"id": "D1", "name": "人眼审查", "conclusion": "fail", "summary": "一句话要点"},
    {"id": "D2", "name": "单元测试", "conclusion": "fail", "summary": "缺异常输入与并发用例"},
    {"id": "D3", "name": "静态扫描", "conclusion": "tool-missing", "summary": "无 checkstyle 配置，grep 兜底"},
    {"id": "D4", "name": "安全审查", "conclusion": "fail", "summary": "SQL 字符串拼接"},
    {"id": "D5", "name": "可观测性", "conclusion": "fail", "summary": "创建订单无指标埋点"},
    {"id": "D6", "name": "历史数据", "conclusion": "manual", "summary": "新增枚举值需 DBA 确认"}
  ],
  "issues": [
    {
      "id": "P1",
      "dim": "D1",
      "level": "阻塞",
      "title": "事务内调用外部 HTTP，回滚后外部已生效",
      "where": "src/main/java/com/x/order/OrderService.java:88",
      "evidence": "@Transactional\npublic Long create(...) { ... }",
      "impact": "外部扣库存成功但本地事务回滚，产生不一致",
      "advice": "外部调用移出事务，改为事务提交后异步投递 + 补偿",
      "status": "",
      "note": ""
    }
  ],
  "unverified": [
    {"item": "静态扫描", "reason": "项目无 checkstyle / sonar 配置，仅 grep 兜底"}
  ],
  "manual": [
    {"dim": "D6", "item": "历史数据：t_order.status 新增 PAID_SPLIT 枚举值",
     "owner": "DBA + 交易 owner",
     "confirm": "存量数据是否会读到该新值、线上是否已有旧版本实例",
     "impact": "旧实例反序列化新枚举会抛异常"}
  ],
  "outside": [
    {"desc": "OrderMapper.xml 还有一处 N+1 未整改（不在本次范围）", "ref": "OrderMapper.xml:120"}
  ]
}
```

### 字段规则

| 字段 | 取值 | 必填 |
|---|---|---|
| `dims[].id` | `D1`~`D6`，顺序即页面分组顺序 | 是 |
| `dims[].name` | 六维名称：人眼审查 / 单元测试 / 静态扫描 / 安全审查 / 可观测性 / 历史数据 | 是 |
| `dims[].conclusion` | `pass` / `fail` / `conditional` / `tool-missing` / `unverified` / `na` / `manual` | 是（缺了自检报阻塞） |
| `dims[].summary` | 一句话要点，组头展示；`fail` 时必须能说清缺什么 | 建议 |
| `issues[].id` | `P1`、`P2`…，全局唯一（重复会被点名） | 是 |
| `issues[].dim` | 对应 `dims[].id`；写成不存在的维度会按「未知维度」补一组并报警 | 是 |
| `issues[].level` | `阻塞` / `严重` / `一般` / `建议`，判据见 SKILL.md「级别判据」 | 是 |
| `issues[].title` | 一句话问题（可独立读懂，不写「有问题」） | 是 |
| `issues[].where` | `file:line`；给不出精确行号写 `file` + 符号名 | 是 |
| `issues[].evidence` | 代码片段 / 命令输出，多行用 `\n` | 是 |
| `issues[].impact` | 不修会怎样；`阻塞` / `严重` 必填 | 是（阻塞/严重） |
| `issues[].advice` | 怎么改，具体到可执行 | 是 |
| `issues[].status` | 留空 = 待处理；也可预填 `fixed` 等 | 否 |
| `issues[].note` | 接受风险 / 误报的依据，或修复说明 | 否 |
| `unverified[].reason` | 缺工具 / 缺环境 / 缺依赖，具体到能解除 | 是 |
| `manual[].owner` / `.confirm` | 找谁确认 / 确认什么，缺了自检会点名 | 是 |
| `manual[].dim` | 归属维度（有多个维度待确认时必填） | 否 |
| `manual[].impact` | 不确认的后果（上线风险） | 建议 |
| `meta.overall` | 一般留空，由页面自动推导；手填且与推导不一致会红字标出 | 否 |

### 页面自动计算（不要手填这些）

- **总体结论** `verdict`：未闭环 `阻塞` → `不通过`；无阻塞但有未闭环 `严重` → `有条件通过`；六维里有 `tool-missing` / `unverified` → `未验证`（不得给通过）；否则 `通过`。
- **闭环率**：`status` ∈ {`fixed`, `false`} 记为闭环；`accepted`（接受风险）仍算未闭环。
- **规则**：`阻塞` 项不允许 `accepted`（自检报阻塞），必须真修或标误报并写依据。

## 2. 会话内摘要模板

```
【代码验收】<分支> @ <commit> · <N> 个文件 +<x>/-<y>
结论：不通过（存在 2 条未闭环阻塞）
D1 人眼审查：不通过 — 事务内调外部 HTTP（OrderService.java:88）
D2 单元测试：不通过 — 缺异常输入与并发用例，现有测试无法失败
D3 静态扫描：工具未执行 — 无 checkstyle/sonar，grep 兜底
D4 安全审查：不通过 — UserDao.java:42 SQL 拼接（严重）
D5 可观测性：不通过 — 创建订单无指标埋点
D6 历史数据：待人工确认 — t_order.status 新增枚举，需 DBA + 交易 owner 确认
未验证：order-task 模块（依赖外部 MQ，本地起不来）
报告：代码验收-feature-order-size-check-20250314.html（已打开）
```

## 3. Markdown 报告（备用）

用户明确只要文本、或环境无法打开浏览器时使用：

```
【代码验收报告】
范围：<分支> @ <commit>，<N> 个文件，+<x>/-<y>
总体结论：不通过（未闭环阻塞 2 / 严重 1）

维度总览：
| 维度 | 结论 | 问题 | 未闭环 | 要点 |
|------|------|------|--------|------|

问题明细：
| id | 维度 | 级别 | 位置 | 问题 | 状态 |
|----|------|------|------|------|------|

### 明细
#### P1 [阻塞] 事务内调用外部 HTTP
- 位置：OrderService.java:88
- 证据：``` ... ```
- 影响：...
- 建议：...

未验证：<项> — <原因>
需人工确认：<项> — 找 <谁> 确认 <什么>，不确认的后果 <...>
范围外发现：<描述>（<ref>）
```

## 4. 结论口径

- **通过**：无未闭环阻塞、无未闭环严重，且六维都不是「未验证 / 工具未执行」。
- **有条件通过**：无未闭环阻塞；有未闭环严重项，且已明确「接受风险 + 理由」（需用户同意）。
- **不通过**：存在未闭环阻塞项，或手填结论与推导冲突。
- **未验证**：关键维度因环境 / 工具缺失无法判定——此时不能给「通过」。
