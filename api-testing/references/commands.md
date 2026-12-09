# 执行命令与断言

> 原则：每条用例的执行命令要能原样贴进 `evidence`；断言用脚本，不靠肉眼。
> 环境默认本地启动：先按「零、本地启动与端口分配」把项目跑起来，再执行下面的请求。

## 零、本地启动与端口分配（默认路径）

> 目标：多个项目并行时各占各的端口，不抢默认端口；同一项目重跑复用，测完释放。

### 0.1 端口探测与分配

```bash
# 端口是否被监听（有输出 = 被占用）
port_busy() { lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1; }

# 从 preferred 起向上找第一个空闲端口（最多试 50 个）
pick_port() {
  local p="${1:-8080}" max=$(( ${1:-8080} + 50 ))
  while [ "$p" -le "$max" ]; do
    port_busy "$p" || { echo "$p"; return 0; }
    p=$((p+1))
  done
  echo "no free port in ${1:-8080}..$max" >&2; return 1
}

PORT=$(pick_port 8080)   # 项目默认端口作为起点
```

### 0.2 端口登记表（多项目防冲突）

```bash
REG_DIR="${TMPDIR:-/tmp}/api-testing"
REG="$REG_DIR/ports.tsv"        # 列：slug  port  pid  cmd
mkdir -p "$REG_DIR"
SLUG=$(echo "$PWD" | tr '/ ' '__')   # 用项目路径做唯一键

# 本项目是否已登记且进程还活着 → 复用，不重复起
if grep -q "^$SLUG\b" "$REG" 2>/dev/null; then
  read -r _ old_port old_pid < <(grep "^$SLUG\b" "$REG")
  if kill -0 "$old_pid" 2>/dev/null; then
    echo "复用 $SLUG → 端口 $old_port (pid $old_pid)"; PORT=$old_port
  else
    grep -v "^$SLUG\b" "$REG" > "$REG.tmp" && mv "$REG.tmp" "$REG"   # 清死行
  fi
fi

# 登记（启动成功后写）
register() { echo -e "$SLUG\t$PORT\t$PID\t$1" >> "$REG"; }
# 注销
unregister() { grep -v "^$SLUG\b" "$REG" > "$REG.tmp" && mv "$REG.tmp" "$REG"; }

# 查看当前所有项目占用
column -t "$REG" 2>/dev/null || cat "$REG"
```

### 0.3 各栈启动（用参数改端口，不改配置）

```bash
# Spring Boot（Maven）
mvn spring-boot:run -Dspring-boot.run.arguments="--server.port=$PORT" > "$REG_DIR/$SLUG.log" 2>&1 &
PID=$!

# Spring Boot（jar）
java -jar app.jar --server.port=$PORT > "$REG_DIR/$SLUG.log" 2>&1 &
PID=$!

# Gradle
./gradlew bootRun --args="--server.port=$PORT" > "$REG_DIR/$SLUG.log" 2>&1 &
PID=$!

# Node
PORT=$PORT npm run dev > "$REG_DIR/$SLUG.log" 2>&1 & PID=$!
npx next dev -p "$PORT" > "$REG_DIR/$SLUG.log" 2>&1 & PID=$!
npx vite --port "$PORT" > "$REG_DIR/$SLUG.log" 2>&1 & PID=$!

# Python
uvicorn app:app --port "$PORT" > "$REG_DIR/$SLUG.log" 2>&1 & PID=$!

# Go
PORT=$PORT go run . > "$REG_DIR/$SLUG.log" 2>&1 & PID=$!
```

> 改端口的优先级：启动参数 > 环境变量 > 配置文件。**不要**为了跑起来去改 `application.yml` / `package.json`。

### 0.4 就绪探测（等端口监听，不靠 sleep 拍脑袋）

```bash
wait_ready() {
  local url="$1" timeout="${2:-120}" t=0
  until curl -sS -o /dev/null --max-time 2 "$url"; do
    sleep 2; t=$((t+2))
    if [ "$t" -ge "$timeout" ]; then echo "启动超时 ${timeout}s，看日志 $REG_DIR/$SLUG.log" >&2; return 1; fi
    kill -0 "$PID" 2>/dev/null || { echo "进程已退出，看日志 $REG_DIR/$SLUG.log" >&2; return 1; }
  done
  echo "已就绪：$url"
}

BASE="http://127.0.0.1:$PORT"
wait_ready "$BASE/health" 120 || wait_ready "$BASE/" 30   # 没有 /health 就用根路径或登录页
register "<启动命令>"
```

### 0.5 收尾（自动执行，不留给用户）

```bash
# 推荐：脚本开头就挂 trap，无论正常结束 / 报错 / Ctrl-C 都自动关
cleanup() {
  [ -n "$PID" ] && kill "$PID" 2>/dev/null && wait "$PID" 2>/dev/null
  unregister 2>/dev/null
  echo "已自动关闭 $SLUG (pid $PID)，端口 $PORT 已释放"
}
trap cleanup EXIT INT TERM

# 测试跑完后确认端口真的释放（无输出 = 已释放）
lsof -nP -iTCP:"$PORT" -sTCP:LISTEN
```

> 本地启动的项目：**测试完成后必须自动关闭**本次启动的进程并释放端口，不把关闭交给用户手动做。
> 关闭失败或进程残留时，在报告结论里写明 PID 与原因。

```bash
# 残留清理：按登记表逐个杀
# while read -r s p pid cmd; do kill "$pid" 2>/dev/null; done < "$REG"
```

### 0.6 多项目并行检查

```bash
# 启动前先看全局登记，确认要用的端口没被别的项目占
cat "$REG_DIR/ports.tsv"
# 同一端口出现两次 = 冲突，后启动的必须顺延
awk '{print $2}' "$REG_DIR/ports.tsv" | sort | uniq -d
```

## 一、基础请求

```bash
BASE=https://test-api.example.com
# 本地启动时：BASE=http://127.0.0.1:$PORT（PORT 来自端口登记表）

# GET + 记录状态码 / 耗时 / 响应体
curl -sS -o resp.json -w 'HTTP %{http_code}  %{time_total}s\n' \
  -b cookies.txt \
  -H 'X-Mall-Id: 1001' \
  "$BASE/admin/order/list?page=1&size=10"

# POST JSON
curl -sS -X POST "$BASE/admin/order/create" \
  -b cookies.txt -H 'Content-Type: application/json' -H 'X-Mall-Id: 1001' \
  -d '{"shopId":2001,"items":[{"skuId":501,"num":2}]}' | jq .

# C 端带 token
curl -sS -H 'Authorization: Bearer eyJhbGci...' "$BASE/api/app/order/list?page=1"
```

## 二、断言

```bash
# 断言 HTTP 状态码
code=$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/admin/order/list")
[ "$code" = "401" ] && echo PASS || echo "FAIL: 期望 401 实际 $code"

# 断言业务码 + 字段
curl -sS "$BASE/admin/order/list?page=1&size=10" -b cookies.txt \
  | jq -e '.code == 0 and (.data.list | length) == 3' > /dev/null \
  && echo PASS || echo FAIL

# 断言空数据返回数组而非 null
curl -sS "$BASE/admin/order/list?mallId=9999" -b cookies.txt \
  | jq -e '.data.list | type == "array"' > /dev/null && echo PASS || echo FAIL

# 断言跨租户隔离：A 身份查 B 数据必须拿不到
curl -sS "$BASE/admin/order/detail?id=11" -b cookies.txt -H 'X-Mall-Id: 1001' \
  | jq -e '.code != 0 or .data == null' > /dev/null && echo PASS || echo "FAIL: 越权读到 B 租户数据"
```

## 三、批量执行（带进度）

```bash
# 逐条跑，输出 用例id + 结果
while IFS='|' read -r id url expect; do
  code=$(curl -sS -o /dev/null -w '%{http_code}' -b cookies.txt "$BASE$url")
  [ "$code" = "$expect" ] && r=PASS || r="FAIL($code≠$expect)"
  echo "$id  $r  $url"
done < cases.txt
```

`cases.txt` 格式：`C1|/admin/order/list?page=1|200`

## 四、并发与幂等

```bash
# 10 并发打同一接口，统计状态码分布
seq 10 | xargs -P10 -I{} curl -sS -o /dev/null -w '%{http_code}\n' \
  -b cookies.txt -H 'X-Mall-Id: 1001' "$BASE/admin/order/list?page=1" | sort | uniq -c

# 幂等：同一 idempotency-key 连发 2 次，验证只落 1 条
for i in 1 2; do
  curl -sS -X POST "$BASE/admin/order/create" -b cookies.txt \
    -H 'Content-Type: application/json' -H 'Idempotency-Key: test-001' \
    -d '{"shopId":2001,"items":[{"skuId":501,"num":1}]}' | jq -r '.data.orderId'
done
# 期望两次返回同一 orderId
```

## 五、登录与凭证

```bash
# B 端：登录存 Cookie
curl -sS -c cookies.txt -X POST "$BASE/admin/login" \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin@1001","password":"Test@123"}' | jq .

# C 端：登录取 token
TOKEN=$(curl -sS -X POST "$BASE/api/app/login" \
  -H 'Content-Type: application/json' \
  -d '{"phone":"13800000001","code":"123456"}' | jq -r '.data.token')
echo "$TOKEN"

# 验证 Cookie 是否有效
curl -sS -b cookies.txt -o /dev/null -w '%{http_code}\n' "$BASE/admin/user/info"
```

## 六、环境探测

```bash
# 环境是否可达
curl -sS -o /dev/null -w '%{http_code}\n' --max-time 5 "$BASE/health"

# 本地启动：确认端口仍归本项目（防止被别的项目抢走）
lsof -nP -iTCP:"$PORT" -sTCP:LISTEN

# 接口是否存在（区分 404 与 401）
curl -sS -o /dev/null -w '%{http_code}\n' "$BASE/admin/order/list"
```

## 七、代码侧取证

```bash
# 找接口入口
rg -n "@(Get|Post|Put|Delete|Request)Mapping" src/main/java --glob '*Controller.java'

# 找校验注解（判断边界值上限）
rg -n "@(NotNull|NotBlank|Size|Min|Max|Pattern|Range|Valid)" src/main/java --glob '*DTO.java'

# 找租户字段来源
rg -n "mallId|mall_id|groupId|shopId" src/main/java --glob '*Controller.java'

# 确认 SQL 是否带租户隔离条件
rg -n "mall_id" src/main/resources/mapper/
```

## 八、结果记录模板

每条用例执行后填：

```
用例：C7 订单列表 · size 超过上限 101
命令：curl -sS -o /dev/null -w '%{http_code}' -b cookies.txt -H 'X-Mall-Id: 1001' \
      "$BASE/admin/order/list?page=1&size=101"
期望：400（提示 size 范围 1~100）
实际：200，返回 100 条数据（静默截断，未报错）
结论：失败
证据：HTTP 200；响应 .data.list 长度 = 100；代码 OrderService.java:88 校验 1~100 但未抛异常
```
