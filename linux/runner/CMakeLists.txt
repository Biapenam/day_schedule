cmake_minimum_required(VERSION 3.13)
project(runner LANGUAGES CXX)

# 定义应用构建目标。如需重命名，请修改
# 顶层 CMakeLists.txt 中的 BINARY_NAME。
# 直接修改这里的目标名称会导致 `flutter run` 无法运行。
#
# 为应用新增的源文件应列在这里。
add_executable(${BINARY_NAME}
  "main.cc"
  "my_application.cc"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
)

# 应用标准构建设置。
# 如果应用需要不同的构建设置，可移除此调用。
apply_standard_settings(${BINARY_NAME})

# 添加应用标识符对应的预处理器宏。
add_definitions(-DAPPLICATION_ID="${APPLICATION_ID}")

# 链接依赖库。应用专用的依赖库也在这里添加。
target_link_libraries(${BINARY_NAME} PRIVATE flutter)
target_link_libraries(${BINARY_NAME} PRIVATE PkgConfig::GTK)

target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")
