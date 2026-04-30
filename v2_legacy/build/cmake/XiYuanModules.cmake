#==============================================================================
# XiYuan Mailbox - CMake 模块
#==============================================================================

# 模块版本
set(XIYUAN_VERSION_MAJOR 2)
set(XIYUAN_VERSION_MINOR 0)
set(XIYUAN_VERSION_PATCH 0)
set(XIYUAN_VERSION "${XIYUAN_VERSION_MAJOR}.${XIYUAN_VERSION_MINOR}.${XIYUAN_VERSION_PATCH}")

#==============================================================================
# 查找 Lua
#==============================================================================

find_package(Lua 5.4 REQUIRED)

#==============================================================================
# 编译 C 扩展
#==============================================================================

macro(compile_xiyuan_module name)
    set(MODULE_NAME "xiyuan_${name}")
    set(MODULE_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/../ext/src/xiyuan_${name}.c")

    if(EXISTS ${MODULE_SOURCE})
        add_library(${MODULE_NAME} SHARED ${MODULE_SOURCE})

        target_include_directories(${MODULE_NAME} PUBLIC
            ${CMAKE_CURRENT_SOURCE_DIR}/../ext/include
            ${LUA_INCLUDE_DIR}
        )

        target_link_libraries(${MODULE_NAME} PUBLIC
            ${LUA_LIBRARIES}
            ${OPENSSL_LIBRARIES}
            ${ZLIB_LIBRARIES}
            pthread
            dl
        )

        set_target_properties(${MODULE_NAME} PROPERTIES
            PREFIX ""
            OUTPUT_NAME ${MODULE_NAME}
            LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib
        )

        install(TARGETS ${MODULE_NAME}
                LIBRARY DESTINATION ${INSTALL_LIB_DIR}
        )
    endif()
endmacro()

# 编译所有模块
compile_xiyuan_module(socket)
compile_xiyuan_module(tls)
compile_xiyuan_module(thread)
compile_xiyuan_module(dns)
compile_xiyuan_module(json)
compile_xiyuan_module(regex)
compile_xiyuan_module(fs)

#==============================================================================
# 工具函数
#==============================================================================

# 创建版本信息文件
function(create_version_file output_file)
    file(WRITE ${output_file} "
-- XiYuan Mailbox Version
return {
    version = \"${XIYUAN_VERSION}\",
    major = ${XIYUAN_VERSION_MAJOR},
    minor = ${XIYUAN_VERSION_MINOR},
    patch = ${XIYUAN_VERSION_PATCH},
    codename = \"汐渊\",
    build_date = \"${CMAKE_CURRENT_TIME}\",
}
")
endfunction()

#==============================================================================
# 测试
#==============================================================================

enable_testing()

# 添加测试目录
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../tests ${CMAKE_BINARY_DIR}/tests)
