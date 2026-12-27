# flutter test 不会执行桌面应用的插件构建。只链接插件提供的引擎和 FFI 桥。
cmake_minimum_required(VERSION 3.15)
project(service_form_test LANGUAGES C CXX)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
include("${QJS_ROOT}/cxx/quickjs.cmake")
find_package(Threads REQUIRED)
add_library(flutter_qjs_next_plugin SHARED ${QJS_FFI_SOURCES})
target_link_libraries(flutter_qjs_next_plugin PRIVATE quickjs Threads::Threads)
if(MSVC)
  target_compile_features(flutter_qjs_next_plugin PRIVATE cxx_std_20)
  target_compile_options(flutter_qjs_next_plugin PRIVATE /utf-8 /wd4576 /wd4244)
else()
  target_compile_features(flutter_qjs_next_plugin PRIVATE cxx_std_17)
endif()
set_target_properties(flutter_qjs_next_plugin PROPERTIES
  LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/.."
  RUNTIME_OUTPUT_DIRECTORY_DEBUG "${CMAKE_BINARY_DIR}/..")
