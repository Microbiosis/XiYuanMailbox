cmake_minimum_required(VERSION 3.10)
project(XiYuanMailbox VERSION 2.0.0 LANGUAGES C)

#==============================================================================
# 项目配置
#==============================================================================

set(PROJECT_NAME "XiYuan Mailbox")
set(PROJECT_DESCRIPTION "Secure and Modern Email Client")
set(PROJECT_VENDOR "XiYuan Team")
set(PROJECT_CONTACT "contact@xiyuan.io")

# C 标准
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# 编译选项
set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -Wall -Wextra -fPIC")
set(CMAKE_C_FLAGS_DEBUG "-g -O0 -DDEBUG")
set(CMAKE_C_FLAGS_RELEASE "-O3 -DNDEBUG")

# 输出目录
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)

# 安装目录
set(INSTALL_INCLUDE_DIR "include/xiyuan")
set(INSTALL_LIB_DIR "lib")
set(INSTALL_BIN_DIR "bin")

#==============================================================================
# 查找依赖
#==============================================================================

# 查找 OpenSSL
find_package(OpenSSL REQUIRED)
include_directories(${OPENSSL_INCLUDE_DIR})

# 查找 zlib
find_package(ZLIB REQUIRED)
include_directories(${ZLIB_INCLUDE_DIR})

#==============================================================================
# 编译选项
#==============================================================================

# 跨平台定义
add_definitions(-DXIYUAN_PLATFORM_LINUX)

# 调试模式
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    add_definitions(-DXIYUAN_DEBUG)
endif()

# 64 位系统
if(CMAKE_SIZEOF_VOID_P EQUAL 8)
    add_definitions(-DXIYUAN_64BIT)
endif()

#==============================================================================
# 子项目
#==============================================================================

# C 扩展模块
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../ext ext)

#==============================================================================
# 安装规则
#==============================================================================

# 安装头文件
install(DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/../ext/include/
        DESTINATION ${INSTALL_INCLUDE_DIR}
        FILES_MATCHING PATTERN "*.h")

# 安装库文件
install(DIRECTORY ${CMAKE_BINARY_DIR}/lib/
        DESTINATION ${INSTALL_LIB_DIR}
        FILES_MATCHING PATTERN "*.so" "*.a")

# 安装脚本
install(PROGRAMS ${CMAKE_CURRENT_SOURCE_DIR}/../bin/xiyuan.lua
        DESTINATION ${INSTALL_BIN_DIR})

#==============================================================================
# 导出配置
#==============================================================================

# 配置 pkg-config 文件
configure_file(
    ${CMAKE_CURRENT_SOURCE_DIR}/xiyuan.pc.in
    ${CMAKE_BINARY_DIR}/xiyuan.pc
    @ONLY
)
install(FILES ${CMAKE_BINARY_DIR}/xiyuan.pc
        DESTINATION pkgconfig)
