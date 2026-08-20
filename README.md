# Upgrading Spring Cloud to 2025.1.3 fixes this issue.

# spring-cloud-alibaba-issues-4359

This project is created to test [spring-cloud-alibaba#4359](https://github.com/alibaba/spring-cloud-alibaba/issues/4359), ultimately confirming that **the issue is NOT related to spring-cloud-alibaba**.

## Problem Description

When Spring Cloud refreshes configuration (e.g., triggered by Nacos config changes), `ConfigurationPropertiesRebinder` attempts to rebind all `@ConfigurationProperties` beans. It fails when encountering `RedisRateLimiter` and `RequestRateLimiterGatewayFilterFactory` (from Spring Cloud Gateway), because neither class has a default no-arg constructor:

```
Failed to instantiate [org.springframework.cloud.gateway.filter.ratelimit.RedisRateLimiter]: No default constructor found
Failed to instantiate [org.springframework.cloud.gateway.filter.factory.RequestRateLimiterGatewayFilterFactory]: No default constructor found
```

## Conclusion

**This issue is NOT related to spring-cloud-alibaba.**

This project verifies that by:

- **Not using** any spring-cloud-alibaba dependencies
- Using **Consul** as the configuration center (equivalent to Nacos triggering config refresh)
- Depending on Spring Cloud Gateway, which includes `RedisRateLimiter` and `RequestRateLimiterGatewayFilterFactory`
- When Consul config changes trigger a `RefreshEvent`, Spring Cloud Commons' `ConfigurationPropertiesRebinder` attempts to rebind these two classes in the same way, reproducing the identical WARN logs

## Root Cause

The root cause lies in **Spring Cloud Commons**' `ConfigurationPropertiesRebinder` mechanism:

- When a `RefreshEvent` is received (regardless of whether from Nacos, Consul, or any other config source), `ConfigurationPropertiesRebinder` iterates over all `@ConfigurationProperties` beans and attempts to reset them
- `RedisRateLimiter` and `RequestRateLimiterGatewayFilterFactory` are annotated with `@ConfigurationProperties`, but have no default no-arg constructor
- `ConfigurationPropertiesRebinder.resetBeanToDefaults()` fails when trying to create new instances via reflection, emitting WARN logs

This is a design issue at the Spring Cloud Gateway / Spring Cloud Commons level, independent of the config source (Nacos, Consul, etc.).

## Project Structure

```
├── pom.xml                          # Spring Boot 4.1.0 + Spring Cloud 2025.1.2, Consul as config center
├── src/main/java/
│   └── cn/com/xuxiaowei/
│       ├── SpringCloudAlibabaIssues4359Application.java
│       ├── controller/
│       │   └── CustomRestController.java        # Exposes /custom/key endpoint
│       └── properties/
│           └── CustomProperties.java            # @RefreshScope + @ConfigurationProperties
├── src/main/resources/
│   └── application.yaml                         # Consul config + Redis config
├── consul-config.sh                              # Consul KV management script
└── consul-config-usage.md                       # Consul config operation guide
```

## How to Reproduce

1. Start Consul (default: `127.0.0.1:8500`)
2. Start this project
3. Write test config using the script:

    ```bash
    ./consul-config.sh put spring-cloud-alibaba-issues-4359 - 'my:
      custom:
        key: hello-from-consul-4359'
    ```

4. Verify the config is loaded:

    ```bash
    curl http://localhost:8080/custom/key
    ```

5. Update the Consul config and observe the logs — you will see the same WARN logs as in the GitHub Issue.

## Key Dependencies

| Dependency | Version |
|---|---|
| Spring Boot | 4.1.0 |
| Spring Cloud | 2025.1.2 |
| Spring Cloud Consul Config | — |
| Spring Cloud Gateway Server WebFlux | — |
| Java | 25 |

> Note: This project **intentionally excludes** any `spring-cloud-alibaba-*` dependencies to prove the issue is unrelated to spring-cloud-alibaba.
