#!/usr/bin/env bash
# 建立帧盒文音 Supabase MCP 本机隧道：127.0.0.1:8081 -> 服务器内 supabase-studio 容器 :3000。
#
# 不经过 Kong：新服务器的 Kong /mcp 路由保持默认 403；宝塔 nginx 把公网域名反代到
# 127.0.0.1:8000，Kong 的 IP 白名单无法区分隧道与公网请求，所以直接连 Studio 容器内网地址。
# MCP 端点：http://127.0.0.1:8081/api/mcp
#
# 用法：scripts/zhenhe_mcp_tunnel.sh        # 建立（已存在则跳过）
#       scripts/zhenhe_mcp_tunnel.sh stop   # 关闭

set -euo pipefail

readonly HOST_ALIAS='zhenhe-server'
readonly LOCAL_PORT=8081

listener_pids() {
  lsof -nP -t -iTCP:"$LOCAL_PORT" -sTCP:LISTEN 2>/dev/null || true
}

if [ "${1:-}" = "stop" ]; then
  pids=$(listener_pids)
  [ -z "$pids" ] && { echo "隧道未运行"; exit 0; }
  # 只结束监听该端口的 ssh 进程。
  for pid in $pids; do
    [ "$(ps -p "$pid" -o comm= | xargs basename)" = "ssh" ] && kill "$pid"
  done
  echo "隧道已关闭"
  exit 0
fi

if [ -n "$(listener_pids)" ]; then
  echo "127.0.0.1:$LOCAL_PORT 已在监听，跳过"
  exit 0
fi

# 容器重建后内网 IP 可能变化，每次建立隧道前重新解析。
studio_ip=$(ssh -o ConnectTimeout=10 "$HOST_ALIAS" \
  'docker inspect supabase-studio --format "{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}"')
if [ -z "$studio_ip" ]; then
  echo "未能解析 supabase-studio 容器 IP" >&2
  exit 1
fi

ssh -fN -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
  -L "127.0.0.1:$LOCAL_PORT:$studio_ip:3000" "$HOST_ALIAS"
echo "隧道已建立：http://127.0.0.1:$LOCAL_PORT/api/mcp -> $studio_ip:3000"
