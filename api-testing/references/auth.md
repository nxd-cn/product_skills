# 身份与租户数据（mallId / groupId / shopId）

> 接口只要涉及 `mallId` / `groupId` / `shopId`，就必须显式给出「谁在调」和「属于哪个租户」。
> 判定顺序：先定接口属于 C 端还是 B 端 → 取对应身份载体 → 记录所属租户 → 再设计隔离用例。

```bash
BASE=https://test-api.example.com   # 先定义，下面命令都用它
# 默认本地启动时：BASE=http://127.0.0.1:$PORT（PORT 取自端口登记表，见 commands.md 第零节）
```

## 一、判定接口属于哪一端

| 信号 | 结论 |
|---|---|
| 路径含 `/api/app` `/api/mini` `/api/h5` `/api/member` `/api/c` | C 端 |
| 路径含 `/admin` `/manage` `/backend` `/sys` `/boss` `/b/` | B 端 |
| 鉴权注解 `@RequireLogin` + 拦截器读 token header | 看 token 类型 |
| 登录接口返回 `JSESSIONID` / 写 Cookie | B 端 |
| 登录接口返回 `token` / `accessToken` / `openid` | C 端 |

判不出来 → 看拦截器 / 网关配置 / 前端请求封装，别猜。

## 二、C 端：用户身份数据

**必须展示**：账号（手机号 / openid）、userId / memberId、token 值、所属 mallId / shopId。

### 取 token 的三种方式（按优先级）

1. **登录接口换取**（最可靠）：

```bash
curl -sS -X POST "$BASE/api/app/login" \
  -H 'Content-Type: application/json' \
  -d '{"phone":"13800000001","code":"123456"}' | jq -r '.data.token'
```

2. **测试环境固定账号**：用户提供，或从配置 / 测试文档里取。
3. **DB 直接查**（前两者不可用时）：

```sql
SELECT id, phone, mall_id, shop_id FROM t_member WHERE phone = '13800000001';
```

> DB 里通常只有用户，没有有效 token；此时需走方式 1 或让后端开测试 token。

### 携带方式（照代码来，别猜）

| 代码里的取法 | 请求里怎么带 |
|---|---|
| `request.getHeader("Authorization")` | `-H 'Authorization: Bearer <token>'` |
| `request.getHeader("token")` | `-H 'token: <token>'` |
| `@RequestParam("token")` | URL 参数 `?token=<token>` |
| `openid` 由前端传 | `?openid=<openid>`（安全性差，顺带记一条风险） |

### 记录格式

```
C端会员：13800000001 / userId=9001 / openid=oXyz123
token：eyJhbGciOiJIUzI1NiJ9....
租户：mallId=1001 shopId=2001
```

## 三、B 端：登录 Cookie 数据

**必须展示**：账号、角色、Cookie 名与值、所属 mallId / groupId / shopId。

### 登录并保存 Cookie

```bash
# 1) 登录，Cookie 写入文件
curl -sS -c cookies.txt -X POST "$BASE/admin/login" \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin@1001","password":"Test@123"}' | jq .

# 2) 查看拿到的 Cookie
cat cookies.txt

# 3) 后续请求复用
curl -sS -b cookies.txt "$BASE/admin/order/list?page=1&size=10"
```

- 表单登录（老系统常见）：`-d 'username=admin&password=Test@123'`，去掉 JSON header。
- 有图形验证码 / 滑块：让用户提供一次有效 Cookie，或后端开测试环境免验证码开关。
- Cookie 过期：重新登录，别复用旧文件。

### 多角色 / 多租户

准备至少两个账号，用于越权与隔离用例：

| 账号 | 角色 | 租户 | 用途 |
|---|---|---|---|
| `admin@1001` | 管理员 | mallId=1001 groupId=3001 | 正常路径、A 租户数据 |
| `admin@1002` | 管理员 | mallId=1002 groupId=3002 | 跨租户隔离（B 租户） |
| `staff@1001` | 普通员工 | mallId=1001 | 权限不足用例 |

## 四、租户字段来源判定

读代码确认 `mallId` / `groupId` / `shopId` 从哪来，决定用例怎么写：

| 来源 | 代码特征 | 用例重点 |
|---|---|---|
| Header | `@RequestHeader("X-Mall-Id")` | 缺失 / 空 / 传他人租户 |
| Query | `@RequestParam Long mallId` | 同上 + 与身份不一致 |
| Token claim | `JwtUtil.getMallId(token)` | 传参篡改应被忽略（以身份为准） |
| 服务端上下文 | `TenantContext.getMallId()`（ThreadLocal） | 确认上下文由拦截器写入，且不信任前端 |
| 多级下钻 | `mallId` → `groupId` → `shopId` | 交叉非法组合：groupId 不属于 mallId、shopId 不属于 groupId |

**必查代码点**：Mapper / SQL 里是否带租户条件。

```bash
# 有隔离条件 = 正常；没有 = 越权风险，必须出跨租户用例
rg -n "mall_id|mallId" src/main/resources/mapper/ | head -20
```

## 五、租户测试数据准备

至少两套租户数据，否则隔离用例无法验证：

```sql
-- A 租户：mallId=1001，有 3 条订单
INSERT INTO t_order (id, mall_id, shop_id, status) VALUES (1, 1001, 2001, 'PAID');
-- B 租户：mallId=1002，有 2 条订单
INSERT INTO t_order (id, mall_id, shop_id, status) VALUES (11, 1002, 2002, 'PAID');
```

- 造数方式写清：SQL 脚本 / 接口调用 / 后台页面。
- **清理方式必须写清**：`DELETE FROM t_order WHERE id IN (1,11);`，执行后确认清理干净。
- 生产环境禁止造数；测试环境写接口需用户确认。

## 六、凭证安全

- HTML 报告里放的是**测试环境**凭证。为便于直接复制执行，报告内展示全文；交付时提示用户「含测试环境 token / Cookie，勿提交到公开仓库」。
- 不把生产 token / 密码写进任何文件。
- 写进对话、日志、交付说明（非报告本体）时对 token 做部分掩码：`eyJhbGci...（后 6 位 abc123）`。
