#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

#include <functional>
#include <memory>
#include <string>

// 支持高 DPI 感知的 Win32 窗口基类。
// 派生类可重写相关方法，
// 自定义渲染方式和输入处理。
class Win32Window {
 public:
  struct Point {
    unsigned int x;
    unsigned int y;
    Point(unsigned int x, unsigned int y) : x(x), y(y) {}
  };

  struct Size {
    unsigned int width;
    unsigned int height;
    Size(unsigned int width, unsigned int height)
        : width(width), height(height) {}
  };

  Win32Window();
  virtual ~Win32Window();

  // 创建标题为 |title| 的 Win32 窗口。
  // 位置和尺寸由 |origin| 和 |size| 指定，新窗口在默认显示器上创建。
  // 操作系统以物理像素接收窗口尺寸。
  // 为保持显示尺寸一致，函数会按默认显示器的比例
  // 缩放传入的宽度和高度。窗口初始处于隐藏状态，
  // 调用 |Show| 后才显示。创建成功时返回 true。
  bool Create(const std::wstring& title, const Point& origin, const Size& size);

  // 显示当前窗口。显示成功时返回 true。
  bool Show();

  // 释放窗口占用的系统资源。
  void Destroy();

  // 将 |content| 插入窗口树。
  void SetChildContent(HWND content);

  // 返回底层窗口句柄，供调用方设置图标等窗口属性。
  // 如果窗口已销毁，则返回 nullptr。
  HWND GetHandle();

  // 设为 true 后，关闭此窗口会退出应用。
  void SetQuitOnClose(bool quit_on_close);

  // 返回表示当前客户区边界的 RECT。
  RECT GetClientArea();

 protected:
  // 处理和分派与鼠标、窗口尺寸变化及 DPI 相关的消息，
  // 并将处理工作交给相关成员方法，
  // 供派生类重写。
  virtual LRESULT MessageHandler(HWND window,
                                 UINT const message,
                                 WPARAM const wparam,
                                 LPARAM const lparam) noexcept;

  // 调用 CreateAndShow 时执行，供派生类初始化窗口。
  // 如果初始化失败，派生类应返回 false。
  virtual bool OnCreate();

  // 调用 Destroy 时执行。
  virtual void OnDestroy();

 private:
  friend class WindowClassRegistrar;

  // 由系统消息循环调用的回调。非客户区创建时，
  // 在 WM_NCCREATE 消息中为该区域启用自动 DPI 缩放，
  // 使非客户区能够自动适应 DPI 变化。
  // 其他窗口消息交由
  // MessageHandler 处理。
  static LRESULT CALLBACK WndProc(HWND const window,
                                  UINT const message,
                                  WPARAM const wparam,
                                  LPARAM const lparam) noexcept;

  // 获取与 |window| 关联的类实例指针。
  static Win32Window* GetThisFromHandle(HWND const window) noexcept;

  // 更新窗口边框主题，使其与系统主题一致。
  static void UpdateTheme(HWND const window);

  bool quit_on_close_ = false;

  // 顶层窗口的句柄。
  HWND window_handle_ = nullptr;

  // 承载内容的窗口句柄。
  HWND child_content_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_
