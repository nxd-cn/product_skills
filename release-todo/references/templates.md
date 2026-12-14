# 模板与数据 schema

## 1. 范围声明（会话内先发）

```
范围：<仓库> @ <分支> <commit短哈希>｜改动 <N> 文件（新增 <n> / 修改 <m> / 删除 <k>）
排除：target/、bin/、node_modules/、*.lock、生成物
其他仓库：<仓库2> <分支> <commit>（同上）
```

## 2. 待办条目字段（唯一真相，HTML 内嵌 JSON 同构）

| 字段 | 必填 | 说明 |
|---|---|---|
| `id` | 是 | 类别前缀 + 序号：`A1` 站点 / `B1` 索引 / `C1` TSP / `D1` 菜单权限 / `E1` 其他依赖 |
| `category` | 是 | `site` / `index` / `tsp` / `menu` / `extra` |
| `title` | 是 | 动词开头，一句话说清做什么，例：`发布 mc-shoppingmall-open-host` |
| `action` | 是 | 具体动作步骤，可含命令或控制台路径 |
| `evidence` | 是 | `文件:行号` 或 `环境 + 配置key` 或 `控制台 > 菜单路径`；无证据写 `待确认：<原因>` |
| `where` | 是 | 落点：模块路径 / 环境文件 / 控制台位置 / 库名 |
| `owner` | 是 | 角色：后端 / 前端 / DBA / 运维 / 权限管理员 / 测试 / 产品 |
| `verify` | 是 | 怎么验证已生效，可执行、可观察 |
| `level` | 是 | `P0` 不发就出事故 / `P1` 影响功能 / `P2` 优化项 |
| `status` | 是 | `todo` 未开始 / `doing` 进行中 / `done` 已完成 / `confirm` 待确认 / `na` 不适用 |
| `rollback` | 否 | 回滚动作；所有 P0 条目必须有 |
| `deps` | 否 | 依赖的条目 id 数组，例 `["Q1","C1"]`；未完成则页面标「被阻塞」 |
| `target` | 否 | 执行对象（站点 / 库 / 控制台）。用于「按执行对象汇总」；缺省时取 `where` 第一个分句 |
| `envs` | 否 | 适用环境数组，如 `["test","product"]`。有值时条目状态由各环境状态聚合，卡片上出现环境按钮 |
| `envStatus` | 否 | 各环境初始状态，如 `{"test":"done","product":"todo"}`；导入导出时保留 |
| `env` | 否 | 单环境简化写法，等价于 `envs: ["test"]` |
| `note` | 否 | 备注；`na` 必须写不适用理由；`confirm` 必须写找谁确认 |

### 环境状态聚合

- 条目有 `envs` 时，整体状态由各环境聚合：全部 `done/na` → `done`；有 `doing` → `doing`；有 `confirm` → `confirm`；全 `na` → `na`；否则 `todo`。
- 环境进度单独统计（页面「总体进度」下的环境 chips）：`test 1/3`、`product 0/5`，`na` 不计入分母。
- 卡片上的环境按钮点击顺序：未开始 → 进行中 → 已完成 → 不适用 → 未开始。
- 卡片主勾选/主状态按钮会**同时作用于所有环境**；需要分开推进时用环境按钮。
- 有 `envs` 但没给 `envStatus` 时，用条目 `status` 作为各环境默认值（兼容旧数据）。

### 质检规则（页面会点名）

| 规则 | 级别 | 处理 |
|---|---|---|
| `id` 重复 | 阻塞 | 改编号，否则状态会串 |
| 缺 `action` / `where` / `evidence` / `owner` / `verify` | 阻塞 | 补齐后才能交差 |
| `level=P0` 缺 `rollback` | 严重 | 补回滚动作或下调级别 |
| `status=na` 缺 `note` | 一般 | 写不适用依据 |
| `status=confirm` 缺 `note` | 一般 | 写找谁确认 |
| 未填 `meta.release`（发布窗口 / 单号） | 建议 | 上线清单应能对上发布单 |
| `category=extra` 且整类为空 | — | 不算错，但 SKILL 的 E 类要写「无 + 依据」 |

### 示例

```json
{
  "id": "A1",
  "category": "site",
  "title": "发布 mc-shoppingmall-open-host",
  "action": "先发 mc-shoppingmall-common，再发 open-host；发完调用 /TiktokApplet/ProductSync/item 验证",
  "evidence": "mc-shoppingmall-open-host/src/main/java/com/jd/mallcoo/shoppingmall/open/host/service/controller/TiktokAppletController.java:24",
  "where": "仓库 mallcoo-shopping-java / 模块 mc-shoppingmall-open-host；环境 test→product",
  "owner": "后端",
  "verify": "发布后 curl 该路由返回 200，TSP 投递 1 条任务被消费",
  "rollback": "回滚到上一发布包；新路由无调用方前可直接下线",
  "level": "P0",
  "status": "todo",
  "note": ""
}
```

```json
{
  "id": "B2",
  "category": "index",
  "title": "dwd_external_source_mapping 增加组合索引",
  "action": "执行 DDL：ALTER TABLE ... ADD KEY idx_desm_dsi_et_tc_eri (...)；预计 200 万行，gh-ost 在线执行，低峰窗口",
  "evidence": "mc-user-identity/sql/mysql/04_dwd_external_task.sql:22",
  "where": "MySQL / product 库；执行人 DBA，上线前执行",
  "owner": "DBA",
  "verify": "SHOW INDEX FROM dwd_external_source_mapping 出现该索引；EXPLAIN 目标查询走该索引",
  "level": "P0",
  "status": "todo",
  "note": ""
}
```

```json
{
  "id": "C1",
  "category": "tsp",
  "title": "TSP 控制台注册路由 /TiktokApplet/ProductSync/item",
  "action": "在 TSP 应用 mc-tsp（product appId=xxx）下新增路由，指向 open-host 站点；suffix 使用 TiktokApplet_ProductSync",
  "evidence": "mc-shoppingmall-task-order-service/src/main/java/com/jd/mallcoo/shoppingmall/taskorder/tiktokapplet/TTProductSyncService.java:188",
  "where": "TSP 控制台 > 应用 > 路由配置；配置项 mallcoo.tsp.app.id=xxx（application.properties:237）",
  "owner": "后端",
  "verify": "控制台可见该路由；投递 1 条任务，open-host 日志出现对应请求",
  "rollback": "控制台下线路由；代码回退到旧 routeUrl/suffix（在途任务先跑完或清队列）",
  "deps": ["Q1"],
  "level": "P0",
  "status": "todo",
  "note": "product 与 test 的 appId 不同，需分别确认"
}
```

```json
{
  "id": "D1",
  "category": "menu",
  "title": "MallMenu.xml 新增商品同步菜单并注册权限码",
  "action": "在 MallMenu.xml 的商品管理 menuBox 下新增 <menuNav title=\"商品同步\" permissionName=\"TiktokProductSync\" url=\"/MallProduct/Sync?mallID={mallID}\"/>；权限平台 siteID=14 注册 TiktokProductSync；授权给商场管理员角色",
  "evidence": "net6/ShoppingMall.CMS.WebSite/ShoppingMall.CMS.WebSite/SysMenu/MallMenu.xml:22（同类节点）；ShoppingMall.Shared/ShoppingMall.Enum/PermissionType.cs:12（枚举）",
  "where": "CMS WebSite 站点；权限平台站点 ID=14",
  "owner": "后端 + 权限管理员",
  "verify": "有权限账号：菜单可见、页面可进；无权限账号：菜单不可见，直接调接口返回 403",
  "level": "P1",
  "status": "todo",
  "note": "GroupMenu / ShopMenu 是否同步需产品确认"
}
```

```json
{
  "id": "E1",
  "category": "extra",
  "title": "新增数据字典类型并初始化商场数据",
  "action": "MallDataDictType 新增枚举值；按商场插入默认字典行（脚本幂等，可重复执行）",
  "evidence": "net6/ShoppingMall.Shared/ShoppingMall.Enum/MallDataDictType.cs:12",
  "where": "CMS 站点 + MySQL / 全商场",
  "owner": "后端",
  "verify": "后台字典页面可见新类型；新商场开通时带默认值",
  "rollback": "删除字典行并下线枚举引用；已产生业务数据需先评估",
  "level": "P1",
  "status": "todo",
  "note": ""
}
```

> E 类可有多条（MQ / 三方 / 初始化数据 / 缓存 / 域名证书 / 监控 / 灰度开关）；没有就整类为空，但 SKILL 里必须写「无 + 依据」。

## 3. HTML 内嵌数据结构

```json
{
  "meta": {
    "title": "上线待办",
    "range": "mallcoo-shopping-java @ feature/xxx a1b2c3d｜改动 12 文件",
    "date": "2025-01-01",
    "author": "",
    "release": "发布窗口 2025-01-01 22:00 / 发布单 #123（可选）",
    "note": "含环境配置，勿提交公开仓库"
  },
  "items": [ /* 上面的条目对象数组 */ ],
  "pending": [
    { "id": "Q1", "question": "product 环境 appId 由谁申请？", "owner": "运维", "impact": "C1/C2 无法上线" }
  ],
  "outside": [
    { "desc": "范围外发现：某处日志打印手机号", "ref": "Xxx.java:88" }
  ]
}
```

- `pending` = 待确认项，必须写「找谁确认、确认什么、不确认的后果」；闭环后给该条加 `"status": "done"`，被它阻塞的条目会自动解除。
- `items[].deps` 可指向条目 id，也可指向 `pending` 的 id（此时按待确认是否闭环判断阻塞）。
- `outside` = 范围外发现，只记录，不进入待办统计。
- `meta.release` = 发布窗口 / 发布单号（可选）。
- 页面质检规则见 §2「质检规则」；有阻塞级问题时右侧栏质检面板标红，不得直接交差。
- 页面布局（模板已实现）：顶部一行 KPI（点数字筛选）→ 粘性工具栏（类别页签 / 搜索 / 隐藏已完成 / 紧凑 / 筛选▾ / 更多▾）→ 清单（未完成 P0 置顶红色区块 + A~E 分组表，组头粘性「N 条 · 剩 M」；每条一行，点行展开详情）→ 右侧栏（进度环 + 环境进度 + 质检 + 执行对象汇总 + 待确认，可折叠）。填 JSON 即可，不要改模板的 `<style>` / `<script>`。
- 条目一多，靠三件事保住可读性：`level` 驱动行左侧色条（P0 红 / P1 黄 / P2 无）、未完成 P0 置顶、默认隐藏已完成 + 紧凑行。所以 **`level` 一定要填准**，否则层次感会丢。
- 生成后自动用 `open` / `xdg-open` / `start` 在浏览器打开；无图形界面时给出 `file://` 绝对路径。

## 4. Markdown 导出格式（HTML 内「下载 .md」生成同构内容）

```markdown
# 上线待办 · <分支> @ <commit>

- 范围：<改动 N 文件（+a / -d / 未跟踪 u）>
- 生成时间：<YYYY-MM-DD>
- 进度：已完成 x/y（不适用 k，P0 剩 n）
- 环境：test a/b · product c/d

## A. 需要发布的站点

- [ ] **A1 发布 mc-shoppingmall-open-host**（P0 · 后端 · 未开始）
  - 动作：先发 common，再发 open-host
  - 落点：`mc-shoppingmall-open-host`，test→product
  - 证据：`.../TiktokAppletController.java:24`
  - 环境：test ✓ / product ○
  - 验证：curl 路由 200 + 投递任务被消费
  - 回滚：回滚到上一发布包

## B. 新增/变更表的索引

- [ ] **B1 ...**

## C. TSP 需要的配置

- [ ] **C1 ...**

## D. 权限与菜单配置

- [ ] **D1 ...**

## E. 其他上线依赖

- [ ] **E1 ...**

## 待确认

- Q1（运维）：product 环境 appId 由谁申请？不确认则 C1/C2 无法上线

## 附：范围外发现

- 某处日志打印手机号 `Xxx.java:88`
```

## 5. 会话内摘要（≤20 行）

```markdown
范围：<仓库> @ <分支> <commit>｜<N> 文件（+a/-d/未跟踪 u）

A 站点（3）：mc-shoppingmall-common、open-host、task-order-service
B 索引（2）：dwd_identity_record 新增 idx_ir_key；无其他新表
C TSP（2）：新路由 /TiktokApplet/ProductSync/item → open-host；product appId 待申请
D 菜单权限（1）：MallMenu 新增 TiktokProductSync，权限平台 siteID=14 注册 + 商场管理员授权
E 其他依赖（2）：MQ 新增 coupon.expire 队列绑定；字典类型 Product_Reject 初始化数据

P0（不发就出事故）
- A1 发布 open-host（依赖 common 先发）
- C1 TSP 注册路由（未注册则任务全部堆积）

阻塞链
- C1 → Q1（appId 未申请）
- D1 → Q2（菜单文件范围未定）

待确认
- Q1 运维：product appId 申请流程
- Q2 产品：GroupMenu / ShopMenu 是否同步加节点

清单：上线待办-<分支>-<YYYYMMDD>.html
```

## 6. 常见漏项速查（写清单时对照）

| 现象 | 漏了什么 |
|---|---|
| 只发业务 host，没发引用公共库的 task-host | A 类：公共库引用方 |
| 只改了 `product.properties`，没安排发版 | A 类：仅配置改动也需发布/重启 |
| 新表建了，查询慢 | B 类：查询场景未反推索引 |
| 索引加在 `biz_status` 单列上 | B 类：区分度低不该单建 |
| 代码里投递成功，任务一直不执行 | C 类：routeUrl 未在控制台注册，或指向错站点 |
| test 通过、product 失败 | C 类：appId 按环境不同，未逐环境核对 |
| 超管能用，商场管理员看不到菜单 | D 类：权限码未注册 / 角色未授权 / 只加了一个菜单文件 |
| 菜单能点，进去 404 | D 类：菜单 url 与 Controller 路由不一致 |
| 菜单能进，接口 403 | D 类：接口侧权限校验未注册或未授权 |
| 消息发出去了，没人消费 | E 类：MQ exchange/queue/routingKey 未绑定 |
| 上线当天才发现三方 appId 要审批 | E 类：三方应用没提前列，没有提前量 |
| 新字典类型后台下拉框是空的 | E 类：初始化数据/字典值未插 |
| 出事了不知道怎么退 | A/B 类：P0 条目没有回滚动作 |
| 大表加索引把库拖死 | B 类：未评估表规模与在线 DDL |
| 上线后没人知道好了没 | A 类：没有发布后冒烟项 |

## 7. 按执行对象汇总（手写模板）

页面已按 `target` 自动生成此表并支持「复制汇总表」；下面是贴发布单 / 群里的手写格式：

```markdown
| 站点 | 要做的事 | P0 |
|---|---|---|
| mc-shoppingmall-common | 先发（A1） | ✓ |
| mc-shoppingmall-open-host | 发版（A1）+ 冒烟路由 | ✓ |
| mc-shoppingmall-task-order-service | 配置改后重启（A2） | |
| CMS WebSite | MallMenu.xml 发版（D1）+ 权限注册 | |
| MySQL(product) | 索引 DDL（B1）+ 字典初始化（E1） | ✓ |
```
