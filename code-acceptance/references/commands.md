# 验收命令速查

> 只读命令优先；任何会改文件 / 改数据 / 改历史的命令一律先确认。命令按项目实际技术栈取用，跑不了就标「未验证」。

## 1. 范围与基线

```bash
git rev-parse --abbrev-ref HEAD          # 当前分支
git rev-parse --short HEAD               # 基线 commit
git status --porcelain                   # 改动清单（含未跟踪）
git diff HEAD --stat                     # 改动概览
git diff HEAD                            # 已跟踪改动内容
git diff --cached                        # 仅暂存区
git ls-files --others --exclude-standard # 未跟踪新文件（必须单独读）
git log --oneline -10                    # 近期提交，判断改动意图

# 用户给定 commit 区间 / 分支
git diff A..B --stat
git diff main...HEAD --stat
```

## 2. 人眼审查辅助

```bash
# 圈复杂度粗筛：分支关键字密度
grep -nE '\b(if|else if|for|while|case|catch|\?\?|&&|\|\|)\b' <file> | wc -l

# 空 catch / 吞异常
grep -nE 'catch\s*\([^)]*\)\s*\{\s*\}' -r <dir>
grep -nE 'catch\s*\(' -A3 -r <dir> | grep -E 'return null|return false|return 0'

# 资源未释放线索
grep -nE 'new (FileInputStream|FileOutputStream|BufferedReader|Connection|Socket)' -r <dir>
grep -nE '\.(close|unlock|release)\(' -r <dir>

# 循环内 IO / 查询
grep -nE 'for\s*\(|while\s*\(' -A5 -r <dir> | grep -E 'query|select|save|insert|http|request'
```

## 3. 单元测试

```bash
# Java / Maven
mvn -q test -Dtest=<TestClass>
mvn -q test
# Java / Gradle
./gradlew test --tests '<pkg.Class>'
# Node
npm test -- --runInBand
npx jest <path>
# Python
pytest -q <path>
# Go
go test ./... -run <TestName> -race -count=1
```

**变异验证（确认测试能失败）**：临时改被测实现的一个条件 / 删一个分支 → 跑对应用例应变红 → 还原。还原后必须再跑一次确认变绿。

## 4. 静态扫描

```bash
# 配置探测
ls checkstyle.xml sonar-project.properties .eslintrc* eslint.config.* golangci.yml .golangci.yml ruff.toml .flake8 2>/dev/null
grep -nE 'checkstyle|pmd|spotbugs|sonar' pom.xml build.gradle* 2>/dev/null

# Maven 插件
mvn -q checkstyle:check
mvn -q pmd:check
mvn -q spotbugs:check
# SonarQube（需服务端）
mvn -q sonar:sonar -Dsonar.host.url=<url>
# Gradle
./gradlew checkstyleMain pmdMain spotbugsMain
# 前端
npx eslint <paths>
npx tsc --noEmit
# Go
golangci-lint run ./...
# Python
ruff check <paths>
```

无配置时 grep 兜底（并标注「工具未执行」）：

```bash
# 魔法值
grep -nE '"[^"]{2,}"|\b[0-9]{2,}\b' <file>
# TODO / FIXME
grep -nE 'TODO|FIXME|XXX|HACK' -r <dir>
# 注释掉的代码
grep -nE '^\s*//\s*(if|for|return|public|private|function|const|let)' -r <dir>
```

## 5. 安全审查

```bash
# SQL 拼接 / 注入
grep -nE '(select|insert|update|delete).*(\+|\$\{|%s|format\()' -ri <dir>
grep -nE 'createQuery|createNativeQuery|executeQuery|rawQuery|exec\(' -r <dir>
# 动态表名 / 排序字段
grep -nE 'order by \$|orderBy\(|tableName|"\s*\+\s*.*(table|column)' -ri <dir>
# 命令注入
grep -nE 'Runtime\.getRuntime|ProcessBuilder|exec\(|child_process|os\.system|subprocess' -r <dir>
# 硬编码密钥
grep -nEi '(password|passwd|secret|token|api[_-]?key|access[_-]?key)\s*[=:]\s*["'"'"'][^"'"'"']{6,}' -r <dir>
# 日志打印敏感信息
grep -nEi '(log|logger|print|console)\.(info|debug|warn|error|log).*(password|passwd|token|secret|idcard|phone|mobile|bankcard|身份证|手机)' -r <dir>
# 鉴权注解缺失线索（Spring）
grep -nE '@(RequestMapping|GetMapping|PostMapping|PutMapping|DeleteMapping)' -r <dir>
# 按前端 id 直查（IDOR 线索）
grep -nE '(findById|getById|selectById|findOne)\(\s*(id|req\.|request\.|params\.)' -r <dir>
```

## 6. 可观测性

```bash
# 日志
grep -nE '(log|logger)\.(info|warn|error|debug)' -r <dir>
grep -nE 'traceId|trace_id|requestId|request_id|MDC' -r <dir>
# 指标埋点
grep -nE 'MeterRegistry|Counter|Timer|Gauge|prometheus|opentelemetry|micrometer|statsd' -r <dir>
# 告警配置
ls -R 2>/dev/null | grep -iE 'alert|prometheus|grafana|sentry' 
grep -nE 'alert|threshold|告警' -ri <dir> --include='*.yml' --include='*.yaml' --include='*.json'
```

## 7. 历史数据

```bash
# 迁移脚本 / DDL
find . -path ./node_modules -prune -o -type f \( -name '*.sql' -o -path '*migration*' -o -path '*migrations*' -o -path '*flyway*' -o -path '*liquibase*' \) -print
# 表结构变更
grep -nEi 'alter table|add column|drop column|modify column|create index|unique' -ri <dir> --include='*.sql'
# 实体 / 表映射变更
grep -nE '@Column|@Table|@Entity' -r <dir>
```

## 8. 报告产出

- 报告默认输出到对话；用户要求落文件时写到项目根目录 `code-acceptance-<分支或日期>.md`。
- 不生成 HTML 页面（除非用户明确要求）。
