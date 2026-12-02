#ifndef RUNNER_UTILS_H_
#define RUNNER_UTILS_H_

#include <string>
#include <vector>

// 为当前进程创建控制台，并将应用运行器和 Flutter 库的
// 标准输出及标准错误流重定向到该控制台。
void CreateAndAttachConsole();

// 接收以空字符结尾的 UTF-16 wchar_t*，
// 返回 UTF-8 编码的 std::string。转换失败时返回空字符串。
std::string Utf8FromUtf16(const wchar_t* utf16_string);

// 将命令行参数读取为 UTF-8 编码的
// std::vector<std::string>。读取失败时返回空容器。
std::vector<std::string> GetCommandLineArguments();

#endif  // RUNNER_UTILS_H_
