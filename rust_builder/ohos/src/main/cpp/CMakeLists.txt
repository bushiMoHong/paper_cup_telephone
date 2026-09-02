# the minimum version of CMake.
cmake_minimum_required(VERSION 3.10)

# Project-level configuration.
set(PROJECT_NAME "rust_lib_paper_cup_telephone")
set(TARGET_LIB_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../../../libs/${OHOS_ARCH})
project(${PROJECT_NAME} LANGUAGES CXX)
if (NOT DEFINED FLUTTER_TARGET_PLATFORM)
    if (OHOS_ARCH STREQUAL "arm64-v8a")
        set(FLUTTER_TARGET_PLATFORM "ohos-arm64")
    elseif(OHOS_ARCH STREQUAL "armeabi-v7a")
        set(FLUTTER_TARGET_PLATFORM "ohos-arm")
    elseif(OHOS_ARCH STREQUAL "x86_64")
        set(FLUTTER_TARGET_PLATFORM "ohos-x64")
    else()
        message(WARNING "Unknown OHOS_ARCH: ${OHOS_ARCH}, defaulting to ohos-arm64")
        set(FLUTTER_TARGET_PLATFORM "ohos-arm64")
    endif()
        message(STATUS "Detected OpenHarmony platform: ${FLUTTER_TARGET_PLATFORM}")
endif()
# cargokit.cmake reads the OHOS native SDK path from $ENV{OHOS_SDK_HOME}, but
# shell environment variables are not reliably forwarded to the CMake process
# (and are not tracked as configure inputs). hvigor always provides the SDK
# path as the OHOS_SDK_NATIVE CMake variable, so forward it explicitly.
# 解决llvm/bin/clang找不到的问题
if (DEFINED OHOS_SDK_NATIVE)
    set(ENV{OHOS_SDK_HOME} "${OHOS_SDK_NATIVE}")  # 设置正确的路径
endif()
include("../../../../cargokit/cmake/cargokit.cmake")
apply_cargokit(${PROJECT_NAME} ../../../../../rust rust_lib_paper_cup_telephone "")
