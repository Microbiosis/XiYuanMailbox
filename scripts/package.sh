#!/bin/bash
#[[
  package.sh - 汐源邮箱打包脚本

  打包汐源邮箱为可分发格式
]]

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# 目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/dist"
PKG_DIR="$BUILD_DIR/package"

# 版本信息
VERSION=$(grep -oP 'version\s*=\s*"\K[^"]+' "$PROJECT_DIR/config/xiyuan.toml" 2>/dev/null || echo "2.0.0")
BUILD="alpha"
PKG_NAME="xiyuan-mailbox-${VERSION}-${BUILD}"

# 平台信息
OS="$(uname -s)"
ARCH="$(uname -m)"

case "$OS" in
    Linux*)
        OS_NAME="linux"
        if [ "$ARCH" == "x86_64" ]; then
            ARCH_NAME="x64"
        elif [ "$ARCH" == "aarch64" ]; then
            ARCH_NAME="arm64"
        else
            ARCH_NAME="x86"
        fi
        ;;
    Darwin*)
        OS_NAME="macos"
        if [ "$ARCH" == "x86_64" ]; then
            ARCH_NAME="x64"
        elif [ "$ARCH" == "arm64" ]; then
            ARCH_NAME="arm64"
        fi
        ;;
    MINGW*|CYGWIN*|MSYS*)
        OS_NAME="windows"
        ARCH_NAME="x64"
        ;;
    *)
        OS_NAME="unknown"
        ARCH_NAME="unknown"
        ;;
esac

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 显示帮助
show_help() {
    cat << EOF
用法: $0 [选项]

选项:
    -h, --help          显示帮助
    -c, --clean        清理构建目录
    -a, --all          打包所有平台
    -t, --tar          创建 tar.gz 包
    -z, --zip          创建 zip 包
    -d, --deb          创建 Debian 包
    -r, --rpm          创建 RPM 包
    -p, --pkg          创建 macOS pkg
    -n, --nsis         创建 Windows NSIS 安装包
    --version=VER       指定版本
    --output=DIR        输出目录

示例:
    $0                  # 打包当前平台
    $0 --tar           # 创建 tar.gz
    $0 --all           # 打包所有平台
    $0 --version=2.0.0 # 指定版本
EOF
}

# 清理
clean() {
    log_info "清理构建目录..."
    rm -rf "$BUILD_DIR"
    log_info "清理完成"
}

# 创建目录结构
prepare() {
    log_info "准备打包环境..."

    rm -rf "$PKG_DIR"
    mkdir -p "$PKG_DIR"
    mkdir -p "$BUILD_DIR"

    # 复制源码
    log_info "复制项目文件..."
    cp -r "$PROJECT_DIR/src" "$PKG_DIR/"
    cp -r "$PROJECT_DIR/config" "$PKG_DIR/"
    cp -r "$PROJECT_DIR/ext" "$PKG_DIR/"
    cp -r "$PROJECT_DIR/assets" "$PKG_DIR/"

    # 复制脚本
    cp "$PROJECT_DIR/scripts/setup.sh" "$PKG_DIR/"
    chmod +x "$PKG_DIR/setup.sh"

    # 复制文档
    cp "$PROJECT_DIR/README.md" "$PKG_DIR/"
    cp "$PROJECT_DIR/LICENSE" "$PKG_DIR/"

    # 创建版本文件
    cat > "$PKG_DIR/VERSION" << EOF
$VERSION
$BUILD
$(date -u +"%Y-%m-%d %H:%M:%S UTC")
EOF

    # 创建启动脚本
    cat > "$PKG_DIR/xiyuan" << 'SCRIPT'
#!/bin/bash
# 汐源邮箱启动脚本

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LUA_CMD="${LUA_CMD:-lua}"

cd "$SCRIPT_DIR"
exec "$LUA_CMD" src/init.lua "$@"
SCRIPT
    chmod +x "$PKG_DIR/xiyuan"
}

# 编译扩展
build_extensions() {
    log_info "编译 C 扩展..."

    if [ -f "$SCRIPT_DIR/build_ext.sh" ]; then
        "$SCRIPT_DIR/build_ext.sh" || log_warn "C 扩展编译失败"
    fi
}

# 创建 tar.gz
package_tar() {
    log_info "创建 tar.gz 包..."

    local output="$BUILD_DIR/${PKG_NAME}-${OS_NAME}-${ARCH_NAME}.tar.gz"

    cd "$PKG_DIR"
    tar -czf "$output" *
    cd "$PROJECT_DIR"

    log_info "创建完成: $output"
}

# 创建 zip
package_zip() {
    log_info "创建 zip 包..."

    local output="$BUILD_DIR/${PKG_NAME}-${OS_NAME}-${ARCH_NAME}.zip"

    cd "$PKG_DIR"
    zip -r "$output" *
    cd "$PROJECT_DIR"

    log_info "创建完成: $output"
}

# 创建 Debian 包
package_deb() {
    log_info "创建 Debian 包..."

    # 检查 dpkg-deb
    if ! command -v dpkg-deb &> /dev/null; then
        log_warn "dpkg-deb 未安装，跳过 Debian 包"
        return
    fi

    local output="$BUILD_DIR/${PKG_NAME}-${OS_NAME}-${ARCH_NAME}.deb"
    local tmp_dir="$BUILD_DIR/deb_tmp"

    rm -rf "$tmp_dir"
    mkdir -p "$tmp_dir/DEBIAN"
    mkdir -p "$tmp_dir/usr/share/xiyuan"
    mkdir -p "$tmp_dir/usr/bin"
    mkdir -p "$tmp_dir/usr/share/applications"
    mkdir -p "$tmp_dir/usr/share/icons/hicolor/256x256/apps"

    # 复制文件
    cp -r "$PKG_DIR"/* "$tmp_dir/usr/share/xiyuan/"
    ln -sf /usr/share/xiyuan/xiyuan "$tmp_dir/usr/bin/xiyuan"

    # 创建 control 文件
    cat > "$tmp_dir/DEBIAN/control" << EOF
Package: xiyuan-mailbox
Version: $VERSION-$BUILD
Section: mail
Priority: optional
Architecture: ${ARCH_NAME}
Depends: lua5.4 (>= 5.4), libssl3
Maintainer: XiYuan Team
Description: XiYuan Mailbox - Secure Email Client
 A modern, secure, and beautiful email client with
 native GUI and TUI support.
EOF

    # 创建 desktop 文件
    cat > "$tmp_dir/usr/share/applications/xiyuan-mailbox.desktop" << EOF
[Desktop Entry]
Name=XiYuan Mailbox
Name[zh_CN]=汐源邮箱
Comment=Secure Email Client
Comment[zh_CN]=安全邮件客户端
Exec=/usr/bin/xiyuan
Icon=xiyuan-mailbox
Terminal=false
Type=Application
Categories=Network;Email;MailClient;
EOF

    # 打包
    dpkg-deb --build "$tmp_dir" "$output"

    log_info "创建完成: $output"
}

# 创建 macOS pkg
package_macos_pkg() {
    log_info "创建 macOS pkg..."

    if ! command -v pkgbuild &> /dev/null; then
        log_warn "pkgbuild 未安装（需要 Xcode），跳过 macOS 包"
        return
    fi

    local output="$BUILD_DIR/${PKG_NAME}-${OS_NAME}-${ARCH_NAME}.pkg"
    local tmp_dir="$BUILD_DIR/pkg_tmp"

    rm -rf "$tmp_dir"
    mkdir -p "$tmp_dir"

    # 复制文件
    cp -r "$PKG_DIR"/* "$tmp_dir/"

    pkgbuild --identifier "com.xiyuan.mailbox" \
             --version "$VERSION" \
             --install-location "/Applications/汐源邮箱.app" \
             "$output"

    log_info "创建完成: $output"
}

# 创建 Windows NSIS 安装包
package_windows_nsis() {
    log_info "创建 Windows NSIS 安装包..."

    if ! command -v makensis &> /dev/null; then
        log_warn "makensis 未安装，跳过 NSIS 包"
        return
    fi

    local output="$BUILD_DIR/${PKG_NAME}-${OS_NAME}-${ARCH_NAME}-setup.exe"

    # 创建 NSIS 脚本
    cat > "$BUILD_DIR/installer.nsi" << 'EOF'
!include "MUI2.nsh"

Name "XiYuan Mailbox"
OutFile "xiyuan-setup.exe"
InstallDir "$PROGRAMFILES64\XiYuan Mailbox"
RequestExecutionLevel admin

!define MUI_ICON "${NSISDIR}\Contrib\Graphics\Icons\modern-install.ico"

Section "Install"
    SetOutPath $INSTDIR
    File /r "package\*.*"
    
    CreateDirectory "$SMPROGRAMS\汐源邮箱"
    CreateShortcut "$SMPROGRAMS\汐源邮箱\汐源邮箱.lnk" "$INSTDIR\xiyuan.bat"
    CreateShortcut "$DESKTOP\汐源邮箱.lnk" "$INSTDIR\xiyuan.bat"
SectionEnd
EOF

    cd "$BUILD_DIR"
    makensis installer.nsi
    cd "$PROJECT_DIR"

    log_info "创建完成: $output"
}

# 显示摘要
show_summary() {
    log_info "========================================="
    log_info "打包完成!"
    log_info "========================================="
    log_info "版本: $VERSION-$BUILD"
    log_info "平台: $OS_NAME-$ARCH_NAME"
    log_info "输出目录: $BUILD_DIR"
    log_info ""
    log_info "生成的文件:"
    ls -la "$BUILD_DIR"/*.tar.gz "$BUILD_DIR"/*.zip "$BUILD_DIR"/*.deb "$BUILD_DIR"/*.pkg "$BUILD_DIR"/*setup*.exe 2>/dev/null || true
}

# 主函数
main() {
    PACKAGE_TYPE="all"
    OUTPUT_DIR=""

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -c|--clean)
                clean
                exit 0
                ;;
            -a|--all)
                PACKAGE_TYPE="all"
                shift
                ;;
            -t|--tar)
                PACKAGE_TYPE="tar"
                shift
                ;;
            -z|--zip)
                PACKAGE_TYPE="zip"
                shift
                ;;
            -d|--deb)
                PACKAGE_TYPE="deb"
                shift
                ;;
            -r|--rpm)
                PACKAGE_TYPE="rpm"
                shift
                ;;
            -p|--pkg)
                PACKAGE_TYPE="pkg"
                shift
                ;;
            -n|--nsis)
                PACKAGE_TYPE="nsis"
                shift
                ;;
            --version=*)
                VERSION="${1#*=}"
                PKG_NAME="xiyuan-mailbox-${VERSION}-${BUILD}"
                shift
                ;;
            --output=*)
                OUTPUT_DIR="${1#*=}"
                shift
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 设置输出目录
    if [ -n "$OUTPUT_DIR" ]; then
        BUILD_DIR="$OUTPUT_DIR"
    fi

    # 准备环境
    prepare

    # 根据类型打包
    case "$PACKAGE_TYPE" in
        tar)
            package_tar
            ;;
        zip)
            package_zip
            ;;
        deb)
            package_deb
            ;;
        pkg)
            package_macos_pkg
            ;;
        nsis)
            package_windows_nsis
            ;;
        all)
            package_tar
            package_zip
            if [ "$OS_NAME" == "linux" ]; then
                package_deb
            elif [ "$OS_NAME" == "macos" ]; then
                package_macos_pkg
            elif [ "$OS_NAME" == "windows" ]; then
                package_windows_nsis
            fi
            ;;
    esac

    show_summary
}

main "$@"
