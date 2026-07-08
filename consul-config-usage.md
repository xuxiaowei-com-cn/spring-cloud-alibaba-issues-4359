# Consul 配置中心 — 操作记录

## 添加配置

```bash
./consul-config.sh put spring-cloud-alibaba-issues-4359 - 'my:
  custom:
    key: hello-from-consul-4359'
```

### 输出

```
==> Consul 地址: 127.0.0.1:8500
==> KV 路径:     config/spring-cloud-alibaba-issues-4359/data
==> 内容:
my:
  custom:
    key: hello-from-consul-4359

✅ 配置写入成功 (HTTP 200)
```

### 对应关系

| Consul KV 路径 | YAML 路径 | Java 类 | 值 |
|---|---|---|---|
| `config/spring-cloud-alibaba-issues-4359/data` | `my.custom.key` | `CustomProperties.key` | `hello-from-consul-4359` |

## 验证配置

```bash
./consul-config.sh get spring-cloud-alibaba-issues-4359 -
```

### 输出

```
==> 读取路径: config/spring-cloud-alibaba-issues-4359/data

--- 配置内容 ---
my:
  custom:
    key: hello-from-consul-4359
```

## 另一种添加方式（HTTP API）

```bash
curl -X PUT http://127.0.0.1:8500/v1/kv/config/spring-cloud-alibaba-issues-4359/data \
  -H "Content-Type: application/x-yaml" \
  -d 'my:
  custom:
    key: hello-from-consul-4359'
```
