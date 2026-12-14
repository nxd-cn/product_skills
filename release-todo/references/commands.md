# 探测命令（上线待办）

所有命令都在**目标仓库根目录**执行；多仓库（java / .NET / 前端）分别跑一遍。
只读命令，不改任何文件、不执行 DDL。

## 0. 范围与基线

```bash
git rev-parse --abbrev-ref HEAD          # 分支
git rev-parse --short HEAD               # commit
git status --porcelain                   # 改动清单（含未跟踪）
git diff HEAD --stat                     # 已跟踪改动概览
git diff HEAD                            # 已跟踪改动内容
git ls-files --others --exclude-standard # 未跟踪新文件（必读）

# 按顶三级目录聚合，快速看动了哪些工程/模块（$NF 兼容重命名项）
git status --porcelain | awk '{print $NF}' | awk -F/ '{print $1"/"$2"/"$3}' | sort | uniq -c | sort -rn

# 指定区间（用户给范围时）
git diff --stat A..B
git log --oneline A..B
```

排除噪声：`target/`、`bin/`、`obj/`、`node_modules/`、`dist/`、`*.lock`、`*.min.js`、图片、二进制。

### 多仓库一次性采集（跨 java / .NET / 前端）

```bash
# 在多个仓库的父目录执行；仓库名换成实际的
for r in repo-java repo-dotnet repo-web; do
  echo "==================== $r"
  git -C "$r" rev-parse --abbrev-ref HEAD; git -C "$r" rev-parse --short HEAD
  git -C "$r" status --porcelain | grep -v -E '(target/|bin/|obj/|node_modules/|dist/|\.lock$)'
  git -C "$r" diff HEAD --stat | tail -3
done
```

## A 类 · 需要发布的站点

### Java（maven 多模块）

```bash
# 1) 改动文件 → 所属模块目录
git diff HEAD --name-only | grep '/src/main/' | sed 's#/src/main/.*##' | sort -u

# 2) 模块 artifactId / 打包方式
for m in $(git diff HEAD --name-only | grep '/src/main/' | sed 's#/src/main/.*##' | sort -u); do
  echo "== $m"; sed -n '1,40p' "$m/pom.xml" 2>/dev/null | grep -E '<artifactId>|<packaging>'
done

# 3) 可发布站点（host / service-host / task-host）清单
find . -maxdepth 2 -type d \( -name '*-host' -o -name '*-service-host' -o -name '*-task-host' -o -name '*-task-service' \) -not -path '*/target/*'

# 4) 谁引用了被改动的公共模块（漏发站点的主要来源）
#    把 <artifactId> 换成实际改动模块名
grep -rn --include=pom.xml '<artifactId>mc-shoppingmall-common</artifactId>' . | grep -v target

# 5) 该模块里是否存在 Spring Boot 启动类（= 可独立部署）
grep -rln '@SpringBootApplication' --include=*.java . | grep -v target
```

### .NET

```bash
# 可发布工程（WebSite / Service）
find . -maxdepth 3 \( -iname '*.WebSite' -o -iname '*.Service' -o -iname '*.Host' \) -type d | grep -v -E '/(bin|obj)/' | head -40

# 改动文件 → 所属工程
git diff HEAD --name-only | grep -E '\.(cs|cshtml|csproj|json)$' | awk -F/ '{print $1"/"$2"/"$3}'

# 是否新增工程（首次部署）
git status --porcelain | grep -E '\.(csproj|sln)$'
```

### 前端 / 小程序

```bash
git diff HEAD --name-only | grep -E '\.(vue|ts|tsx|js|json|wxml|wxss)$' | awk -F/ '{print $1}' | sort -u
ls */package.json 2>/dev/null            # 前端包 = 可发布单元
git status --porcelain | grep -E '(package\.json|vite\.config|app\.json|manifest\.json)$'
```

### 配置项（只改配置也要发版/重启）

```bash
git diff HEAD --name-only | grep -E '(\.properties|\.yml|\.yaml|appsettings.*\.json|\.env)$'
# 新增的环境变量 / Apollo key
git diff HEAD -- '*.properties' '*.yml' '*.json' | grep -E '^\+[^+].*=' | head -60
```

## B 类 · 新增/变更表的索引

```bash
# 1) 本次改动涉及的 SQL
git status --porcelain | grep -E '\.sql$'

# 2) 新增表 / 改表
git diff HEAD -- '*.sql' | grep -E '^\+.*(CREATE TABLE|ALTER TABLE|ADD COLUMN|ADD INDEX|CREATE INDEX|DROP INDEX)'

# 3) 现有索引（沿用命名与字段顺序约定）
grep -nE '(PRIMARY KEY|UNIQUE KEY|KEY |INDEX )' path/to/table.sql

# 4) 新查询条件 → 候选索引字段
git diff HEAD -- '*.java' '*.xml' | grep -E '^\+.*(where|WHERE|order by|ORDER BY|and |AND )' | head -40
grep -rn "select\|Select" --include=*Mapper.xml . | grep -E "where|order by" | head -20

# 5) Doris：前缀索引 / 倒排索引 / 物化视图
grep -nE '(INDEX .*USING INVERTED|DUPLICATE KEY|AGGREGATE KEY|UNIQUE KEY|mv_)' path/to/doris.sql

# 6) Mongo：显式建索引与注解
grep -rn "createIndex\|@Indexed\|@CompoundIndex\|@Document" --include=*.java . | grep -v target
```

判据速查：

| 场景 | 结论 |
|---|---|
| 等值 + 范围混合查询 | 组合索引，等值字段在前，范围字段在后 |
| 已有 `(a,b,c)` | 查询只用 `a`，或 `a,b` → 无需新索引 |
| 单列 `biz_status` / `is_deleted` | 不加（区分度低）；确需则放组合索引最左的次要位置 |
| 分页 `order by create_time desc` | 与过滤条件组成组合索引，避免 filesort |
| 唯一索引 | 上线前先跑 `select ... group by key having count(*)>1` 查冲突 |
| Doris | 明细表用 `USING INVERTED`；高频聚合考虑 `mv_` 物化视图 |
| Mongo | 于启动时 `createIndex`，索引名 `idx_{集合缩写}_{字段缩写}` |

## C 类 · TSP 需要的配置

```bash
# 1) 谁在投递任务（生产端）
grep -rn --include=*.java -E "setRouteUrl|setSuffix|batchEnqueue|ITaskScheduleService|TspServiceApi|TaskScheduleRequest" . | grep -v target

# 2) 路由与 suffix 的取值（= 控制台要注册的项）
grep -rn --include=*.java -E "setRouteUrl\(\"|setSuffix\(\"|TSP_ROUTEURL|tspSuffix" . | grep -v target

# 3) 全部 TSP 相关配置 key（各仓库命名不同，以代码实际读取为准）
grep -rn --include=*.properties --include=*.yml --include=*.yaml --include=*.json -iE "tsp" . | grep -v -E '/(target|bin|obj|node_modules)/'

# 4) 环境差异：按环境文件逐个看，空值即待办
grep -rn -iE "tsp.*(app.?id|host|route|url|apollo|meta)" \
  --include=dev.properties --include=test.properties --include=product.properties . | grep -v target

# 5) 消费端：routeUrl 对应的 Controller（决定"消费站点"）
grep -rn --include=*.java -E '@RequestMapping\("/?(TiktokApplet|JDCPT|Product|order|discountCoupon)' . | grep -v target

# 6) 是否有定时任务 / cron / 注解式任务
grep -rn --include=*.java -E "@Scheduled|cron =|@Job|@Task" . | grep -v target

# 7) 幂等 / 重试 / 死信
grep -rn --include=*.java -iE "(retry|dead.?letter|idempot|幂等)" . | grep -v target | head -20
```

产出对照表（每条都要填齐）：

| 配置项 | 例 | 落点 |
|---|---|---|
| appId | `939de84ff0eeffe8`（test）/ `b979460f7664be8d`（product） | 控制台 + `application.properties` / Apollo |
| routeUrl | `/TiktokApplet/ProductSync/item` | TSP 控制台路由配置 |
| suffix | `TiktokApplet_ProductSync` | 代码常量 + 控制台 |
| host | `tsp-service` / `http://tsp.service-t.mallcoo.cn/` | `mallcoo.tsp.host` / `tsp.service.url` |
| apollo | `mc.tsp` / `Fat` / `http://apollometa.service-t.mallcoo.cn/` | `tsp.config.apollo.*` |
| 消费站点 | 哪个 host 的哪个 Controller | 路由配置里指向的站点 |
| 重试/死信 | 次数、间隔、补偿 | 控制台 + 代码 |

## D 类 · 权限与菜单配置

```bash
# 1) 后台菜单文件全量（各角色视图）
find . -path '*SysMenu*' -name '*.xml' -not -path '*/bin/*' -not -path '*/obj/*'

# 2) 新增/改动涉及的菜单节点
git diff HEAD -- '*SysMenu*' '*.xml' | grep -E '^\+.*(menuNav|menuBox)' | head -40

# 3) 代码里实际校验的权限码（必须与控制台注册一致）
grep -rn --include=*.cs --include=*.java -E "IsHasPermission|HavePermission|AppointHavePermission|GetUserPermission|CheckHasPermission" . | grep -v -E '/(bin|obj|target)/'

# 4) 权限码枚举 / 常量清单（新增权限码要加在这里）
grep -rn --include=*.cs -A 400 "enum PermissionType" . | grep -E '^\S+[-:][0-9]+[-:]\s+[A-Za-z_]+,?$' | head -60
grep -rn --include=*.java -E "permission|PERMISSION" --include=*Constant*.java . | head -20

# 5) 菜单 url 与 Controller 路由是否对得上
grep -oE 'url="/[^"?]+' path/to/MallMenu.xml | sort -u

# 6) 站点 ID / 租户维度授权
grep -rn --include=*.cs -E "siteID: *[0-9]+|SiteID\." . | grep -v -E '/(bin|obj)/' | head -20
grep -rn --include=*.cs -E "menuBoxAuth|mallIds|CheckCurrentUserHasMallPermission" . | grep -v -E '/(bin|obj)/' | head -20
```

产出对照表：

| 项 | 要写清 |
|---|---|
| 菜单节点 | 文件（`MallMenu.xml` / `GroupMenu.xml` / `ShopMenu.xml` / `PCLMenu.xml` / `NoneMenu.xml`）+ `title` + 行号 |
| 权限码 | `permissionName` 字符串，与枚举、控制台三处拼写完全一致 |
| 权限注册 | 权限平台站点 ID（CMS 侧 `siteID=14`）是否已建该权限 |
| 角色授权 | 授权给哪些角色；不授权的角色应看不到 |
| 商场范围 | 全部商场还是 mallId 白名单 |
| 端点侧 | 小程序 / APP / 移动端入口是否需要同步加 |
| 验证 | 有权限账号：菜单可见 + 页面可进 + 接口 200；无权限账号：菜单不可见 + 直接调接口 403 |

## E 类 · 其他上线依赖

```bash
# MQ：exchange / queue / routingKey / 消费组
grep -rn --include=*.java --include=*.cs -E "TopicExchange|DirectExchange|FanoutExchange|routingKey|RabbitListener|queue\.name|exchange" . | grep -v -E '/(target|bin|obj)/' | head -30
# 配置里的 exchange/queue 名（新拓扑往往要运维建）
grep -rn -iE "(exchange|queue|routing)" --include=*.properties --include=*.yml --include=appsettings*.json . | grep -v -E '/(target|bin|obj)/'

# 三方应用：appId / secret / 回调 / 白名单
grep -rn -iE "(appid|app_id|appsecret|app-secret|clientid|client_secret)" --include=*.properties --include=*.yml --include=*.json --include=*.cs . | grep -v -E '/(target|bin|obj|node_modules)/' | head -30

# 初始化数据：字典 / 码表 / 默认配置
grep -rn --include=*.sql -E "INSERT INTO|REPLACE INTO" . | head -20
grep -rn --include=*.cs "enum .*DataDict|DataDictType" . | head -10

# 缓存 key / 预热
grep -rn --include=*.java --include=*.cs -E "(cacheKey|CacheKey|Redis)" . | grep -v -E '/(target|bin|obj)/' | head -20

# 定时任务注册（除 TSP 之外的 cron / hangfire / job）
grep -rn --include=*.java --include=*.cs -E "(@Scheduled|cron|RecurringJob|AddOrUpdate|Hangfire)" . | grep -v -E '/(target|bin|obj)/' | head -20

# 监控 / 告警 / 日志采集（新增核心接口时要补）
grep -rn -iE "(micrometer|prometheus|meterRegistry|alarm|告警)" --include=*.java --include=*.cs --include=*.yml . | grep -v -E '/(target|bin|obj)/' | head -10
```

| 依赖 | 要写清 |
|---|---|
| MQ | exchange / queue / routingKey / 消费组、谁建、绑定关系、消息格式兼容 |
| 三方 | appId / secret / 回调地址 / IP 白名单 / 证书 / 申请提前量 |
| 初始化数据 | 字典类型与值、默认配置行、角色权限初始数据；脚本还是手工；幂等 |
| 缓存 | key 前缀、是否预热、旧 key 是否清理 |
| 域名/证书/网关 | 新域名、证书、路由、限流、跨域白名单 |
| 监控告警 | dashboard、告警规则、日志采集 |
| 灰度开关 | 开关名、默认值、开启顺序 |

## B 补 · 大表与回滚评估

```bash
# 表规模（只读，换目标库连接方式执行）
# SELECT table_name, table_rows, ROUND(data_length/1024/1024) AS mb
#   FROM information_schema.tables WHERE table_schema='your_db' AND table_name IN ('t1','t2');

# 唯一索引冲突预检（建唯一索引前必跑）
# SELECT k1,k2,COUNT(*) c FROM t GROUP BY k1,k2 HAVING c > 1 LIMIT 20;

# 上线后验证是否走索引
# EXPLAIN SELECT ... ;
```

判据：`table_rows` > 500 万或数据量 > 5GB → 必须写明在线 DDL（gh-ost / pt-online-schema-change）、低峰窗口或分批；每条索引同时给出 `DROP INDEX` 回滚语句。

## 收尾自检命令

```bash
# 清单里每条证据是否真实存在（把路径换成清单里的）
sed -n '24p' path/to/Controller.java

# 配置值是否在环境文件中确实存在
grep -rn "mallcoo.tsp.app.id" --include=*.properties . | grep -v target

# 菜单节点是否确实已写入
grep -n "XxxList" path/to/SysMenu/MallMenu.xml
```

## 生成后打开页面

```bash
# 1. 主仓库根目录生成清单
OUT="上线待办-$(git rev-parse --abbrev-ref HEAD | tr '/' '-')-$(date +%Y%m%d).html"

# 2. 用模板 + 内嵌 JSON 落盘（模板 assets/template.html 只替换 <script id="data"> 内的 JSON）
#    写完必须校验 JSON 能解析
node -e "const fs=require('fs');const s=fs.readFileSync('$OUT','utf8');const m=s.match(/<script id=\"data\" type=\"application\/json\">([\s\S]*?)<\/script>/);JSON.parse(m[1]);console.log('JSON ok')"

# 3. 自动在浏览器打开（macOS / Linux / Windows Git Bash 各一条）
open "$OUT" 2>/dev/null || xdg-open "$OUT" 2>/dev/null || start "" "$OUT" 2>/dev/null || true

# 4. 拿到绝对路径，便于会话里回给用户
echo "file://$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
```

规则：
- 打开失败（无图形界面 / 容器内）不报错、不阻塞，改成把 `file://` 绝对路径贴给用户。
- 不要用 `screencapture` / 截图工具替代打开；用户要的是能直接点的活页面。
- 每次重新生成都重新打开一次（文件名同一天会覆盖，浏览器请刷新而非新开标签）。
