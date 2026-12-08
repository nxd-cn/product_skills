# 执行命令与断言

> 原则：每条用例的执行命令要能原样贴进 `evidence`；断言用脚本，不靠肉眼。

## 一、基础请求

```bash
BASE=https://test-api.example.com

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
