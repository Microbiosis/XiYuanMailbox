# Project-level configuration.
cmake_minimum_required(VERSION 3.14)
project(xiyuan_mailbox LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "xiyuan_mailbox")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# Define build configuration option.
get_property(IS_MULTICONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(IS_MULTICONFIG)
  set(CMAKE_CONFIGURATION_TYPES "Debug;Profile;Release"
    CACHE STRING "" FORCE)
else()
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Debug" CACHE
      STRING "Flutter build mode" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
      "Debug" "Profile" "Release")
  endif()
endif()
# Define settings for the Profile build mode.
set(CMAKE_EXE_LINKER_FLAGS_PROFILE "${CMAKE_EXE_LINKER_FLAGS_RELEASE}")
set(CMAKE_SHARED_LINKER_FLAGS_PROFILE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE}")
set(CMAKE_C_FLAGS_PROFILE "${CMAKE_C_FLAGS_RELEASE}")
set(CMAKE_CXX_FLAGS_PROFILE "${CMAKE_CXX_FLAGS_RELEASE}")

# Use Unicode for all projects.
add_definitions(-DUNICODE -D_UNICODE)

# ── ATL/MFC 探测 ──
# 第三方插件 `flutter_local_notifications_windows` 直接 `#include <atlbase.h>`，
# 需要宿主 VS 安装包含 ATL/MFC 组件。我们通过 CMake / vswhere 自动发现最新
# MSVC 工具集的路径，避免将绝对路径硬编码到某个具体开发机上。
#
# 优先级：
#   1. 用户通过环境变量 `XIYUAN_MSVC_ATLMFC` 显式指定（CI 上常用）
#   2. 通过 vswhere 找到最新 VS 实例 → 最新 MSVC 工具集 → atlmfc 子目录
#   3. 退避到标准默认位置（仅在单开发机场景下生效；CI 建议使用方法 1）
if(MSVC)
  set(_atlmfc_path "")
  if(DEFINED ENV{XIYUAN_MSVC_ATLMFC} AND NOT "$ENV{XIYUAN_MSVC_ATLMFC}" STREQUAL "")
    set(_atlmfc_path "$ENV{XIYUAN_MSVC_ATLMFC}")
  else()
    # vswhere 通常位于 %ProgramFiles(x86)%/Microsoft Visual Studio/Installer/vswhere.exe，
    # CMake 不能直接展开带括号的 env 名，所以直接列举已知位置。
    if(EXISTS "C:/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe")
      set(_vswhere_exe "C:/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe")
    elseif(EXISTS "C:/Program Files/Microsoft Visual Studio/Installer/vswhere.exe")
      set(_vswhere_exe "C:/Program Files/Microsoft Visual Studio/Installer/vswhere.exe")
    else()
      set(_vswhere_exe "")
    endif()
    if(_vswhere_exe)
      execute_process(
        COMMAND "${_vswhere_exe}" -all -products * -property installationPath
        OUTPUT_VARIABLE _vs_install_paths
        OUTPUT_STRIP_TRAILING_WHITESPACE
      )
      string(REPLACE "\n" ";" _vs_install_paths "${_vs_install_paths}")
      foreach(_vs_install_path IN LISTS _vs_install_paths)
        if(NOT _vs_install_path OR NOT EXISTS "${_vs_install_path}")
          continue()
        endif()
        file(GLOB _msvc_toolsets
          LIST_DIRECTORIES true
          "${_vs_install_path}/VC/Tools/MSVC/*"
        )
        if(_msvc_toolsets)
          list(SORT _msvc_toolsets COMPARE NATURAL ORDER DESCENDING)
          list(GET _msvc_toolsets 0 _msvc_root)
          if(EXISTS "${_msvc_root}/atlmfc/include")
            set(_atlmfc_path "${_msvc_root}/atlmfc")
            break()
          endif()
        endif()
      endforeach()
    endif()
  endif()

  if(EXISTS "${_atlmfc_path}/include")
    include_directories("${_atlmfc_path}/include")
  endif()
  if(EXISTS "${_atlmfc_path}/lib/x64")
    link_directories("${_atlmfc_path}/lib/x64")
  endif()
endif()

# ── Rust 宿主 DLL ──
set(RUST_PROJECT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../rust")
set(RUST_DLL "${RUST_PROJECT_DIR}/target/release/xiyuan_core.dll")

add_custom_command(
  OUTPUT "${RUST_DLL}"
  COMMAND cargo build --release --manifest-path "${RUST_PROJECT_DIR}/Cargo.toml"
  COMMENT "Building Rust host library..."
  WORKING_DIRECTORY "${RUST_PROJECT_DIR}"
)
add_custom_target(rust_lib DEPENDS "${RUST_DLL}")

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")


# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
include(flutter/generated_plugins.cmake)


# === Installation ===
# Support files are copied into place next to the executable, so that it can
# run in place. This is done instead of making a separate bundle (as on Linux)
# so that building and running from within Visual Studio will work.
set(BUILD_BUNDLE_DIR "$<TARGET_FILE_DIR:${BINARY_NAME}>")
# Make the "install" step default, as it's required to run.
set(CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD 1)
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

if(PLUGIN_BUNDLED_LIBRARIES)
  install(FILES "${PLUGIN_BUNDLED_LIBRARIES}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Copy the native assets provided by the build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/windows/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  CONFIGURATIONS Profile;Release
  COMPONENT Runtime)

# ── Rust cdylib 安装规则 ──
# 仅当 Cargo 产物存在时安装，避免在纯 Flutter 调试构建（未运行 cargo build）下报错。
if(EXISTS "${RUST_DLL}")
  install(FILES "${RUST_DLL}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()
