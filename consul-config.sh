#!/bin/bash
#===============================================================================
# Consul 配置中心 — 添加配置脚本
#
# 基于 src/main/resources/application.yaml 的配置:
#   host:              127.0.0.1:8500
#   prefix:            config
#   default-context:   application
#   format:            yaml
#   profile-separator: ","
#===============================================================================

set -euo pipefail

# --- 默认值（来源于 application.yaml）------------------------------------------
CONSUL_HOST="${CONSUL_HOST:-127.0.0.1}"
CONSUL_PORT="${CONSUL_PORT:-8500}"
PREFIX="${PREFIX:-config}"
APP_NAME="${APP_NAME:-spring-cloud-alibaba-issues-4359}"
PROFILE_SEPARATOR="${PROFILE_SEPARATOR:-,}"

# --- 帮助信息 ------------------------------------------------------------------
usage() {
    cat << 'EOF'
用法:
  consul-config.sh put  <context> <profile>     <yaml-content>
  consul-config.sh put  <context> <profile> -f  <yaml-file>
  consul-config.sh get  <context> <profile>
  consul-config.sh del  <context> <profile>
  consul-config.sh list [prefix]

参数:
  context   上下文名称（如 application 或应用名）
  profile   profile 名称（如 dev、prod），传 "-" 表示无 profile

环境变量（可通过 export 覆盖默认值）:
  CONSUL_HOST        Consul 地址，默认 127.0.0.1
  CONSUL_PORT        Consul 端口，默认 8500
  PREFIX             配置前缀，默认 config
  APP_NAME           应用名称，默认 spring-cloud-alibaba-issues-4359
  PROFILE_SEPARATOR  profile 分隔符，默认 ","

示例:
  # 全局默认配置（所有服务共享）
  consul-config.sh put application - 'logging.level.root: INFO'

  # 全局 dev 配置
  consul-config.sh put application dev -f global-dev.yaml

  # 本服务默认配置
  consul-config.sh put spring-cloud-alibaba-issues-4359 - -f app.yaml

  # 本服务 dev 配置
  consul-config.sh put spring-cloud-alibaba-issues-4359 dev 'my.custom.key: hello'

  # 查询配置
  consul-config.sh get application dev

  # 删除配置
  consul-config.sh del spring-cloud-alibaba-issues-4359 dev

  # 列出所有配置
  consul-config.sh list

  # 列出指定前缀的配置
  consul-config.sh list config/application
EOF
}

# --- 构建 KV 路径 ---------------------------------------------------------------
build_path() {
    local context="$1"
    local profile="$2"

    if [[ "$profile" == "-" ]]; then
        echo "${PREFIX}/${context}/data"
    else
        # profile 中可能包含逗号（多 profile 组合），不做额外拼接
        echo "${PREFIX}/${context}${PROFILE_SEPARATOR}${profile}/data"
    fi
}

# --- 写入配置 ------------------------------------------------------------------
put_config() {
    local context="$1"
    local profile="$2"
    local content="$3"

    local kv_path
    kv_path=$(build_path "$context" "$profile")

    local url="http://${CONSUL_HOST}:${CONSUL_PORT}/v1/kv/${kv_path}"

    echo "==> Consul 地址: ${CONSUL_HOST}:${CONSUL_PORT}"
    echo "==> KV 路径:     ${kv_path}"
    echo "==> 内容:"
    echo "$content"
    echo ""

    local http_code
    http_code=$(curl -s -o /dev/null -w "%{http_code}" \
        -X PUT \
        -H "Content-Type: application/x-yaml" \
        --data-binary "$content" \
        "$url")

    if [[ "$http_code" == "200" ]]; then
        echo "✅ 配置写入成功 (HTTP ${http_code})"
    else
        echo "❌ 配置写入失败 (HTTP ${http_code})" >&2
        exit 1
    fi
}

# --- 读取配置 ------------------------------------------------------------------
get_config() {
    local context="$1"
    local profile="$2"

    local kv_path
    kv_path=$(build_path "$context" "$profile")

    local url="http://${CONSUL_HOST}:${CONSUL_PORT}/v1/kv/${kv_path}?raw"

    echo "==> 读取路径: ${kv_path}"
    echo ""

    local http_code
    http_code=$(curl -s -o /tmp/consul-get-response.txt -w "%{http_code}" "$url")

    if [[ "$http_code" == "200" ]]; then
        echo "--- 配置内容 ---"
        cat /tmp/consul-get-response.txt
        rm -f /tmp/consul-get-response.txt
    elif [[ "$http_code" == "404" ]]; then
        echo "⚠️  路径不存在 (HTTP 404)"
        rm -f /tmp/consul-get-response.txt
    else
        echo "❌ 读取失败 (HTTP ${http_code})" >&2
        rm -f /tmp/consul-get-response.txt
        exit 1
    fi
}

# --- 删除配置 ------------------------------------------------------------------
del_config() {
    local context="$1"
    local profile="$2"

    local kv_path
    kv_path=$(build_path "$context" "$profile")

    local url="http://${CONSUL_HOST}:${CONSUL_PORT}/v1/kv/${kv_path}"

    echo "==> 删除路径: ${kv_path}"

    local http_code
    http_code=$(curl -s -o /dev/null -w "%{http_code}" \
        -X DELETE \
        "$url")

    if [[ "$http_code" == "200" ]]; then
        echo "✅ 配置删除成功 (HTTP ${http_code})"
    else
        echo "❌ 配置删除失败 (HTTP ${http_code})" >&2
        exit 1
    fi
}

# --- 列出配置 ------------------------------------------------------------------
list_config() {
    local prefix="${1:-${PREFIX}}"

    local url="http://${CONSUL_HOST}:${CONSUL_PORT}/v1/kv/${prefix}?keys"

    echo "==> 列出前缀: ${prefix}"
    echo ""

    local http_code
    http_code=$(curl -s -o /tmp/consul-list-response.txt -w "%{http_code}" "$url")

    if [[ "$http_code" == "200" ]]; then
        cat /tmp/consul-list-response.txt | python3 -m json.tool 2>/dev/null || cat /tmp/consul-list-response.txt
        rm -f /tmp/consul-list-response.txt
    elif [[ "$http_code" == "404" ]]; then
        echo "⚠️  前缀不存在 (HTTP 404)"
        rm -f /tmp/consul-list-response.txt
    else
        echo "❌ 读取失败 (HTTP ${http_code})" >&2
        rm -f /tmp/consul-list-response.txt
        exit 1
    fi
}

# --- 入口 ----------------------------------------------------------------------
main() {
    if [[ $# -lt 1 ]]; then
        usage
        exit 1
    fi

    local action="$1"
    shift

    case "$action" in
        put)
            if [[ $# -lt 2 ]]; then
                echo "❌ put 需要 <context> <profile> [yaml-content | -f <file>]"
                usage
                exit 1
            fi
            local context="$1"
            local profile="$2"
            shift 2

            local content
            if [[ $# -ge 2 && "$1" == "-f" ]]; then
                # 从文件读取
                if [[ ! -f "$2" ]]; then
                    echo "❌ 文件不存在: $2" >&2
                    exit 1
                fi
                content=$(cat "$2")
            elif [[ $# -ge 1 ]]; then
                # 命令行直接传入
                content="$1"
            else
                # 从标准输入读取
                content=$(cat)
            fi

            put_config "$context" "$profile" "$content"
            ;;
        get)
            if [[ $# -lt 2 ]]; then
                echo "❌ get 需要 <context> <profile>"
                usage
                exit 1
            fi
            get_config "$1" "$2"
            ;;
        del)
            if [[ $# -lt 2 ]]; then
                echo "❌ del 需要 <context> <profile>"
                usage
                exit 1
            fi

            local context="$1"
            local profile="$2"

            read -r -p "确认删除 ${PREFIX}/$(build_path "$context" "$profile") ? [y/N] " confirm
            if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
                echo "已取消"
                exit 0
            fi
            del_config "$context" "$profile"
            ;;
        list)
            list_config "${1:-}"
            ;;
        -h|--help|help)
            usage
            ;;
        *)
            echo "❌ 未知操作: $action"
            usage
            exit 1
            ;;
    esac
}

main "$@"
