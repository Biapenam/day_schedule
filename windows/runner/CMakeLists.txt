cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# 定义应用构建目标。如需重命名，请修改
# 顶层 CMakeLists.txt 中的 BINARY_NAME。
# 直接修改这里的目标名称会导致 `flutter run` 无法运行。
#
# 为应用新增的源文件应列在这里。
add_executable(${BINARY_NAME} WIN32
  "flutter_window.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# 应用标准构建设置。
# 如果应用需要不同的构建设置，可移除此调用。
apply_standard_settings(${BINARY_NAME})

# 让 MSVC 按 UTF-8 读取含中文注释的 C++ 源文件。
target_compile_options(${BINARY_NAME} PRIVATE "$<$<COMPILE_LANGUAGE:CXX>:/source-charset:utf-8>")

# 添加构建版本对应的预处理器宏。
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# 禁用可能与 C++ 标准库函数冲突的 Windows 宏。
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# 添加依赖库和头文件搜索目录。
# 应用专用的依赖也在这里添加。
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# 执行由 Flutter 工具负责的构建步骤，此配置必须保留。
add_dependencies(${BINARY_NAME} flutter_assemble)
