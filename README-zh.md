# spring-cloud-alibaba-issues-4359

本项目用于测试 [spring-cloud-alibaba#4359](https://github.com/alibaba/spring-cloud-alibaba/issues/4359)，最终确认**该问题与 spring-cloud-alibaba 无关**。

## 问题描述

在 Spring Cloud 配置刷新时（如 Nacos 配置变更触发 Refresh），`ConfigurationPropertiesRebinder` 会尝试重新绑定所有 `@ConfigurationProperties` Bean。当遇到 `RedisRateLimiter` 和 `RequestRateLimiterGatewayFilterFactory`（来自 Spring Cloud Gateway）时，由于这两个类没有默认无参构造函数，导致报错：

```
Failed to instantiate [org.springframework.cloud.gateway.filter.ratelimit.RedisRateLimiter]: No default constructor found
Failed to instantiate [org.springframework.cloud.gateway.filter.factory.RequestRateLimiterGatewayFilterFactory]: No default constructor found
```

## 结论

**该问题与 spring-cloud-alibaba 无关。**

本项目通过以下方式验证：

- **不使用**任何 spring-cloud-alibaba 依赖
- 使用 **Consul** 作为配置中心（等同于 Nacos 触发配置刷新）
- 依赖了 Spring Cloud Gateway，其包含 `RedisRateLimiter` 和 `RequestRateLimiterGatewayFilterFactory`
- 当 Consul 配置变更触发 `RefreshEvent` 时，Spring Cloud Commons 的 `ConfigurationPropertiesRebinder` 同样会尝试重新绑定这两个类，从而复现相同的 WARN 日志

## 根本原因

问题根因在于 **Spring Cloud Commons** 的 `ConfigurationPropertiesRebinder` 机制：

- 当收到 `RefreshEvent`（无论来自 Nacos、Consul 还是其他配置源）时，`ConfigurationPropertiesRebinder` 会遍历所有 `@ConfigurationProperties` Bean 并尝试重置
- `RedisRateLimiter` 和 `RequestRateLimiterGatewayFilterFactory` 被标记为 `@ConfigurationProperties`，但没有默认无参构造函数
- `ConfigurationPropertiesRebinder.resetBeanToDefaults()` 尝试通过反射创建新实例时失败，输出 WARN 日志

这是 Spring Cloud Gateway / Spring Cloud Commons 层面的设计问题，与配置源（Nacos、Consul 等）无关。

## 建议提交 Issue 的项目

建议向以下项目提交 Issue：

- 首选：https://github.com/spring-cloud/spring-cloud-gateway — 问题直接出在 `RedisRateLimiter` 和 `RequestRateLimiterGatewayFilterFactory`，应为其添加默认无参构造函数
- 备选：https://github.com/spring-cloud/spring-cloud-commons — `ConfigurationPropertiesRebinder` 可以在遇到无默认构造函数的 Bean 时更优雅地处理

## 项目结构

```
├── pom.xml                          # Spring Boot 4.1.0 + Spring Cloud 2025.1.2，Consul 作为配置中心
├── src/main/java/
│   └── cn/com/xuxiaowei/
│       ├── SpringCloudAlibabaIssues4359Application.java
│       ├── controller/
│       │   └── CustomRestController.java        # 暴露 /custom/key 端点
│       └── properties/
│           └── CustomProperties.java            # @RefreshScope + @ConfigurationProperties
├── src/main/resources/
│   └── application.yaml                         # Consul 配置中心 + Redis 配置
├── consul-config.sh                              # Consul KV 管理脚本
└── consul-config-usage.md                       # Consul 配置操作说明
```

## 如何复现

1. 启动 Consul（默认 `127.0.0.1:8500`）
2. 启动本项目
3. 使用脚本写入测试配置：

   ```bash
   ./consul-config.sh put spring-cloud-alibaba-issues-4359 - 'my:
     custom:
       key: hello-from-consul-4359'
   ```

4. 验证配置读取：

   ```bash
   curl http://localhost:8080/custom/key
   ```

5. 更新 Consul 中的配置并观察日志——会看到与 GitHub Issue 中相同的 WARN 日志。

## 关键依赖

| 依赖 | 版本 |
|------|------|
| Spring Boot | 4.1.0 |
| Spring Cloud | 2025.1.2 |
| Spring Cloud Consul Config | — |
| Spring Cloud Gateway Server WebFlux | — |
| Java | 25 |

> 注：本项目**刻意未引入**任何 `spring-cloud-alibaba-*` 依赖，以证明问题与 spring-cloud-alibaba 无关。
