#!/usr/bin/env python3
#[[
  package.py - 汐源邮箱打包工具

  Python 实现的跨平台打包脚本
]]

import os
import sys
import shutil
import argparse
import subprocess
import json
from pathlib import Path
from datetime import datetime

#==============================================================================
# 配置
#==============================================================================

PROJECT_DIR = Path(__file__).parent.parent.parent.resolve()
VERSION = "2.0.0"
BUILD_DIR = PROJECT_DIR / "dist"
PKG_DIR = BUILD_DIR / "package"

# 平台配置
PLATFORMS = {
    "linux-x64": {
        "ext": ".tar.gz",
        "archive": "tar.gz",
        "compiler": None,
    },
    "linux-arm64": {
        "ext": ".tar.gz",
        "archive": "tar.gz",
        "compiler": "aarch64-linux-gnu-gcc",
    },
    "linux-armhf": {
        "ext": ".tar.gz",
        "archive": "tar.gz",
        "compiler": "arm-linux-gnueabihf-gcc",
    },
    "macos-x64": {
        "ext": ".tar.gz",
        "archive": "tar.gz",
        "compiler": None,
    },
    "macos-arm64": {
        "ext": ".tar.gz",
        "archive": "tar.gz",
        "compiler": None,
    },
    "windows-x64": {
        "ext": ".zip",
        "archive": "zip",
        "compiler": "x86_64-w64-mingw32-gcc",
    },
    "windows-x86": {
        "ext": ".zip",
        "archive": "zip",
        "compiler": "i686-w64-mingw32-gcc",
    },
}

#==============================================================================
# 打包函数
#==============================================================================

def log_info(msg):
    print(f"[INFO] {msg}")

def log_warn(msg):
    print(f"[WARN] {msg}")

def log_error(msg):
    print(f"[ERROR] {msg}", file=sys.stderr)

def clean():
    """清理构建目录"""
    log_info("清理构建目录...")
    if BUILD_DIR.exists():
        shutil.rmtree(BUILD_DIR)
    BUILD_DIR.mkdir(parents=True)
    log_info("清理完成")

def prepare():
    """准备打包环境"""
    log_info("准备打包环境...")

    PKG_DIR.mkdir(parents=True, exist_ok=True)

    # 复制项目文件
    items_to_copy = [
        "src",
        "config",
        "ext",
        "assets",
        "bin",
        "docs",
        "scripts",
    ]

    for item in items_to_copy:
        src = PROJECT_DIR / item
        if src.exists():
            log_info(f"  复制: {item}")
            if src.is_dir():
                shutil.copytree(src, PKG_DIR / item, dirs_exist_ok=True)
            else:
                shutil.copy2(src, PKG_DIR / item)

    # 复制脚本
    for script in ["setup.sh", "build_ext.sh", "test.sh"]:
        src = PROJECT_DIR / "scripts" / script
        if src.exists():
            dest = PKG_DIR / script
            shutil.copy2(src, dest)
            dest.chmod(0o755)

    # 创建版本文件
    version_file = PKG_DIR / "VERSION"
    version_file.write_text(f"""{VERSION}
{ datetime.now().isoformat() }
""")

    # 创建启动脚本
    launcher = PKG_DIR / "xiyuan"
    launcher.write_text("""#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LUA_CMD="${LUA_CMD:-lua}"

cd "$SCRIPT_DIR"
exec "$LUA_CMD" src/init.lua "$@"
""")
    launcher.chmod(0o755)

    log_info("打包环境准备完成")

def build_extensions(platform=None):
    """编译 C 扩展"""
    log_info("编译 C 扩展...")

    # 如果有指定的编译器，先设置环境
    if platform and PLATFORMS.get(platform, {}).get("compiler"):
        compiler = PLATFORMS[platform]["compiler"]
        os.environ["CC"] = compiler
        log_info(f"  使用编译器: {compiler}")

    # 执行编译
    try:
        result = subprocess.run(
            ["make", "build"],
            cwd=PROJECT_DIR / "build",
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            log_warn(f"  编译失败: {result.stderr}")
            return False
    except FileNotFoundError:
        log_warn("  make 未找到，跳过编译")
        return False

    return True

def create_archive(platform, ext=None):
    """创建归档文件"""
    if ext is None:
        ext = PLATFORMS.get(platform, {}).get("ext", ".tar.gz")

    archive_name = f"xiyuan-mailbox-{VERSION}-{platform}{ext}"
    archive_path = BUILD_DIR / archive_name

    log_info(f"创建归档: {archive_name}")

    if ext == ".tar.gz":
        result = subprocess.run(
            ["tar", "-czf", str(archive_path), "-C", str(BUILD_DIR), "package"],
            capture_output=True,
        )
    elif ext == ".zip":
        result = subprocess.run(
            ["zip", "-r", str(archive_path), "package"],
            cwd=BUILD_DIR,
            capture_output=True,
        )

    if result.returncode == 0:
        log_info(f"  创建完成: {archive_path}")
        return archive_path
    else:
        log_error(f"  创建失败: {result.stderr}")
        return None

def create_deb_package():
    """创建 Debian 包"""
    log_info("创建 Debian 包...")

    try:
        # 检查 dpkg-deb
        subprocess.run(["dpkg-deb", "--version"], capture_output=True, check=True)
    except (subprocess.CalledProcessError, FileNotFoundError):
        log_warn("dpkg-deb 未安装，跳过")
        return None

    tmp_dir = BUILD_DIR / "deb_tmp"
    pkg_name = f"xiyuan-mailbox_{VERSION}_amd64.deb"

    # 准备包内容
    tmp_dir.mkdir(parents=True, exist_ok=True)
    (tmp_dir / "DEBIAN").mkdir(exist_ok=True)
    (tmp_dir / "usr/share/xiyuan").mkdir(parents=True, exist_ok=True)
    (tmp_dir / "usr/bin").mkdir(parents=True, exist_ok=True)

    # 复制文件
    shutil.copytree(PKG_DIR, tmp_dir / "usr/share/xiyuan", dirs_exist_ok=True)
    (tmp_dir / "usr/bin/xiyuan").symlink_to("/usr/share/xiyuan/xiyuan")

    # 创建 control 文件
    control = tmp_dir / "DEBIAN/control"
    control.write_text(f"""Package: xiyuan-mailbox
Version: {VERSION}
Section: mail
Priority: optional
Architecture: amd64
Depends: lua5.4 (>= 5.4), libssl3
Maintainer: XiYuan Team <contact@xiyuan.io>
Description: XiYuan Mailbox - Secure Email Client
 A modern, secure, and beautiful email client with
 native GUI and TUI support.
""")

    # 打包
    result = subprocess.run(
        ["dpkg-deb", "--build", str(tmp_dir), str(BUILD_DIR / pkg_name)],
        capture_output=True,
    )

    if result.returncode == 0:
        log_info(f"  创建完成: {BUILD_DIR / pkg_name}")
        return BUILD_DIR / pkg_name
    else:
        log_error(f"  创建失败: {result.stderr}")
        return None

def create_installer():
    """创建安装程序"""
    log_info("创建安装程序...")

    # 为不同平台创建安装脚本
    install_script = PKG_DIR / "install.sh"
    install_script.write_text("""#!/bin/bash
# 汐源邮箱安装脚本

set -e

PREFIX="${PREFIX:-/usr/local}"
echo "安装汐源邮箱到: $PREFIX"

# 安装库文件
mkdir -p "$PREFIX/lib/lua/5.5"
cp -r dist/package/ext/build/*.so "$PREFIX/lib/lua/5.5/"

# 安装头文件
mkdir -p "$PREFIX/include/xiyuan"
cp -r ext/include/*.h "$PREFIX/include/xiyuan/"

# 安装脚本
install -m 755 dist/package/xiyuan "$PREFIX/bin/xiyuan"

echo "安装完成!"
""")
    install_script.chmod(0o755)

#==============================================================================
# 主函数
#==============================================================================

def main():
    parser = argparse.ArgumentParser(description="汐源邮箱打包工具")
    parser.add_argument("-c", "--clean", action="store_true", help="清理构建目录")
    parser.add_argument("-p", "--platform", choices=list(PLATFORMS.keys()),
                        help="指定目标平台")
    parser.add_argument("-a", "--all", action="store_true", help="打包所有平台")
    parser.add_argument("--no-compile", action="store_true", help="跳过编译")
    parser.add_argument("-v", "--verbose", action="store_true", help="详细输出")

    args = parser.parse_args()

    # 清理
    if args.clean:
        clean()
        return

    # 准备
    clean()
    prepare()

    # 编译
    if not args.no_compile:
        if args.platform:
            build_extensions(args.platform)
        else:
            build_extensions()

    # 创建安装程序
    create_installer()

    # 打包
    if args.all:
        for platform in PLATFORMS.keys():
            if platform.startswith("windows"):
                ext = ".zip"
            else:
                ext = ".tar.gz"
            create_archive(platform, ext)
    elif args.platform:
        create_archive(args.platform)
    else:
        create_archive("linux-x64")

    # 创建 Debian 包
    create_deb_package()

    # 显示摘要
    log_info("=========================================")
    log_info("打包完成!")
    log_info("=========================================")
    log_info(f"版本: {VERSION}")
    log_info(f"输出目录: {BUILD_DIR}")
    log_info("")
    log_info("生成的文件:")
    for f in BUILD_DIR.glob("*"):
        size = f.stat().st_size
        if size > 1024 * 1024:
            size_str = f"{size / (1024*1024):.1f} MB"
        elif size > 1024:
            size_str = f"{size / 1024:.1f} KB"
        else:
            size_str = f"{size} B"
        log_info(f"  {f.name} ({size_str})")

if __name__ == "__main__":
    main()
