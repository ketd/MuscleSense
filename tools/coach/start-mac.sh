#!/bin/bash
# Optional, local-only Chat Completions service for the iOS Simulator and adb reverse.
set -euo pipefail
umask 077
if [[ "$(uname -ms)" != "Darwin arm64" ]]; then
    echo "此启动脚本仅用于 Apple 芯片 Mac。其他系统可连接自己的兼容服务。" >&2
    exit 1
fi
project="$(cd "$(dirname "$0")/../.." && pwd)"
cache="${MUSCLESENSE_MODEL_DIR:-$project/.build/local-coach}"
mkdir -p "$cache"
cd "$cache"

# Pin the server release and model snapshot. Verify before unpacking or running.
server_sha=e99b49b20044ef858d92aa380d26aba685b1f3b28d5a8a4796aa6d55b8e43198
model_sha=6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e
function check_file() {
    [[ -f "$2" ]] && echo "$1  $2" | shasum -a 256 -c - >/dev/null
}
function get_file() {
    if check_file "$2" "$1"; then return; fi
    echo "首次运行需下载 $1，模型约 1.12 GB。"
    curl --fail --location --proto '=https' --proto-redir '=https' --retry 2 --continue-at - --output "$1.part" "$3"
    if ! check_file "$2" "$1.part"; then
        echo "文件校验失败，请移除 $cache/$1.part 后重试。" >&2
        exit 1
    fi
    mv "$1.part" "$1"
}
get_file server.tgz "$server_sha" 'https://github.com/ggml-org/llama.cpp/releases/download/b13565/llama-b13565-bin-macos-arm64.tar.gz'
get_file qwen.gguf "$model_sha" 'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/91cad51170dc346986eccefdc2dd33a9da36ead9/qwen2.5-1.5b-instruct-q4_k_m.gguf'
tar -xzf server.tgz
echo "肌感私教的本地服务只监听 127.0.0.1:18089，按 Ctrl+C 停止。"
exec ./llama-b13565/llama-server -m qwen.gguf --host 127.0.0.1 --port 18089 --alias muscle-coach \
    --no-webui --no-slots --no-mmproj --log-disable -c 4096 -np 1
