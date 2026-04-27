#!/bin/bash
# 配置加密工具
# Config Encryption Tool

set -e

CONFIG_DIR="config"
SECRETS_FILE="${CONFIG_DIR}/secrets.yaml"
ENCRYPTED_FILE="${CONFIG_DIR}/secrets.enc"
KEY_FILE="${CONFIG_DIR}/secrets.key"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# 检查secrets.yaml是否存在
if [ ! -f "$SECRETS_FILE" ]; then
    # 尝试从模板创建
    if [ -f "${SECRETS_FILE}.example" ]; then
        warn "secrets.yaml 不存在，从模板创建..."
        cp "${SECRETS_FILE}.example" "$SECRETS_FILE"
        info "请编辑 $SECRETS_FILE 填入实际值后重新运行"
        exit 0
    else
        error "找不到 secrets.yaml 或模板文件"
    fi
fi

# 获取或生成密钥
get_key() {
    # 优先从环境变量
    if [ -n "$XIYUAN_CONFIG_KEY" ]; then
        echo "$XIYUAN_CONFIG_KEY"
        return
    fi
    
    # 从本地文件
    if [ -f "$KEY_FILE" ]; then
        cat "$KEY_FILE"
        return
    fi
    
    # 生成新密钥
    info "生成新密钥..."
    local new_key=$(openssl rand -base64 32)
    echo "$new_key" > "$KEY_FILE"
    chmod 600 "$KEY_FILE"
    echo "$new_key"
}

# 加密配置
encrypt() {
    local key="$1"
    info "加密配置文件..."
    
    # 使用OpenSSL AES-256-CBC加密
    openssl enc -aes-256-cbc -salt -pbkdf2 \
        -in "$SECRETS_FILE" \
        -out "$ENCRYPTED_FILE" \
        -pass pass:"$key"
    
    chmod 600 "$ENCRYPTED_FILE"
    info "已生成加密配置: $ENCRYPTED_FILE"
}

# 解密配置（验证用）
decrypt() {
    local key="$1"
    info "验证解密..."
    
    if [ ! -f "$ENCRYPTED_FILE" ]; then
        error "加密文件不存在: $ENCRYPTED_FILE"
    fi
    
    openssl enc -aes-256-cbc -d -pbkdf2 \
        -in "$ENCRYPTED_FILE" \
        -pass pass:"$key" 2>/dev/null
    
    if [ $? -eq 0 ]; then
        info "解密验证成功"
    else
        error "解密验证失败，请检查密钥"
    fi
}

# 主流程
main() {
    echo "=== 汐源邮箱配置加密工具 ==="
    echo ""
    
    local key=$(get_key)
    
    if [ -z "$key" ]; then
        error "无法获取加密密钥"
    fi
    
    encrypt "$key"
    decrypt "$key"
    
    echo ""
    info "配置加密完成"
    echo ""
    echo "使用方式:"
    echo "  1. 通过环境变量: export XIYUAN_CONFIG_KEY='your-key'"
    echo "  2. 或通过密钥文件: config/secrets.key"
    echo ""
    warn "注意: secrets.yaml 和 secrets.key 请勿提交到Git"
}

main "$@"
