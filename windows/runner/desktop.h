#ifndef RUNNER_DESKTOP_H_
#define RUNNER_DESKTOP_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <shobjidl.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <string>

// What the app does around its window: progress on the taskbar, an icon next to
// the clock, sounds. The Dart side is lib/core/services/desktop.dart.
class Desktop {
 public:
  Desktop(HWND window, flutter::BinaryMessenger* messenger);
  ~Desktop();

  Desktop(const Desktop&) = delete;
  Desktop& operator=(const Desktop&) = delete;

  // Brings the window of an app that is running already to the front. False if
  // there is none.
  static bool ShowRunningApp();

  // Shows the window where it was the last time.
  void ShowFirst();

  // Answers a message to the window, or leaves it to others.
  std::optional<LRESULT> HandleMessage(UINT message, WPARAM wparam,
                                       LPARAM lparam);

 private:
  void Call(const flutter::MethodCall<flutter::EncodableValue>& call);

  // `percent` of the work is done; below 0 there is none.
  void SetWork(int percent);
  void SetDark(bool dark);
  void Notify(const std::wstring& title, const std::wstring& text);

  void Show();
  void Hide();
  void Quit();
  void AddIcon();
  void RemoveIcon();
  void ShowMenu();
  void SavePlacement();

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  ITaskbarList3* taskbar_ = nullptr;

  bool working_ = false;
  bool quitting_ = false;
  bool has_icon_ = false;
  bool hidden_before_ = false;
  std::optional<bool> dark_;

  std::wstring open_ = L"Open";
  std::wstring quit_ = L"Quit";
  std::wstring working_title_;
  std::wstring working_text_;
};

#endif  // RUNNER_DESKTOP_H_
