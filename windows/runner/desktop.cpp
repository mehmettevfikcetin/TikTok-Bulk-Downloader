#include "desktop.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <shellapi.h>
#include <strsafe.h>
#include <windowsx.h>

#include <algorithm>

#include "resource.h"

namespace {

// The registry value with the place of the window.
constexpr wchar_t kSettings[] = L"Software\\TikTokIndirici";
constexpr wchar_t kPlacement[] = L"window";

constexpr UINT kIconMessage = WM_APP + 1;
constexpr UINT kIconId = 1;
constexpr UINT kOpen = 1;
constexpr UINT kQuit = 2;

// In units of 1/96 inch, like everything in Flutter.
constexpr int kWidth = 1120;
constexpr int kHeight = 780;
constexpr int kMinWidth = 440;
constexpr int kMinHeight = 560;

// Since Windows 11.
constexpr DWORD kDarkMode = 20;
constexpr DWORD kCaptionColor = 35;

UINT ShowMessage() {
  static const UINT message = RegisterWindowMessageW(L"TikTokIndirici.Show");
  return message;
}

// Explorer has started anew, and forgotten all icons.
UINT TaskbarCreatedMessage() {
  static const UINT message = RegisterWindowMessageW(L"TaskbarCreated");
  return message;
}

std::wstring Wide(const std::string& text) {
  if (text.empty()) return {};
  const int size = MultiByteToWideChar(
      CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  std::wstring wide(size, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()),
                      wide.data(), size);
  return wide;
}

template <typename T>
T Argument(const flutter::MethodCall<flutter::EncodableValue>& call,
           const char* name, T otherwise) {
  const auto* map = std::get_if<flutter::EncodableMap>(call.arguments());
  if (!map) return otherwise;
  const auto entry = map->find(flutter::EncodableValue(name));
  if (entry == map->end()) return otherwise;
  const auto* value = std::get_if<T>(&entry->second);
  return value ? *value : otherwise;
}

std::wstring Text(const flutter::MethodCall<flutter::EncodableValue>& call,
                  const char* name) {
  return Wide(Argument<std::string>(call, name, ""));
}

NOTIFYICONDATAW IconData(HWND window) {
  NOTIFYICONDATAW data{};
  data.cbSize = sizeof(data);
  data.hWnd = window;
  data.uID = kIconId;
  return data;
}

HICON LoadAppIcon(int metric) {
  const int size = GetSystemMetrics(metric);
  return static_cast<HICON>(LoadImageW(GetModuleHandle(nullptr),
                                       MAKEINTRESOURCEW(IDI_APP_ICON),
                                       IMAGE_ICON, size, size, LR_SHARED));
}

}  // namespace

Desktop::Desktop(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tiktok_indirici/desktop",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    Call(call);
    result->Success();
  });
  if (SUCCEEDED(CoCreateInstance(CLSID_TaskbarList, nullptr,
                                 CLSCTX_INPROC_SERVER,
                                 IID_PPV_ARGS(&taskbar_)))) {
    taskbar_->HrInit();
  }
}

Desktop::~Desktop() {
  channel_->SetMethodCallHandler(nullptr);
  RemoveIcon();
  if (taskbar_) taskbar_->Release();
}

void Desktop::Call(const flutter::MethodCall<flutter::EncodableValue>& call) {
  const std::string& method = call.method_name();
  if (method == "setWork") {
    SetWork(Argument<int32_t>(call, "percent", -1));
  } else if (method == "setDark") {
    SetDark(Argument<bool>(call, "dark", false));
  } else if (method == "notify") {
    Notify(Text(call, "title"), Text(call, "text"));
  } else if (method == "playSound") {
    PlaySoundW(Text(call, "path").c_str(), nullptr,
               SND_FILENAME | SND_ASYNC | SND_NODEFAULT);
  } else if (method == "quit") {
    Quit();
  } else if (method == "setTexts") {
    open_ = Text(call, "open");
    quit_ = Text(call, "quit");
    working_title_ = Text(call, "workingTitle");
    working_text_ = Text(call, "workingText");
  }
}

void Desktop::SetWork(int percent) {
  const bool working = percent >= 0;
  if (working != working_) {
    working_ = working;
    // The PC would fall asleep in the middle of a long list.
    SetThreadExecutionState(working ? ES_CONTINUOUS | ES_SYSTEM_REQUIRED
                                    : ES_CONTINUOUS);
  }
  if (!taskbar_) return;
  if (!working) {
    taskbar_->SetProgressState(window_, TBPF_NOPROGRESS);
  } else {
    taskbar_->SetProgressState(window_, TBPF_NORMAL);
    // A bar of 0 cannot be seen.
    taskbar_->SetProgressValue(window_, std::max(percent, 2), 100);
  }
}

void Desktop::SetDark(bool dark) {
  dark_ = dark;
  const BOOL use = dark;
  DwmSetWindowAttribute(window_, kDarkMode, &use, sizeof(use));
  // The title belongs to the page below it.
  const COLORREF background = dark ? RGB(0, 0, 0) : RGB(255, 255, 255);
  DwmSetWindowAttribute(window_, kCaptionColor, &background,
                        sizeof(background));
}

void Desktop::Notify(const std::wstring& title, const std::wstring& text) {
  // Whoever looks at the window sees it there.
  if (GetForegroundWindow() == window_) return;
  AddIcon();
  NOTIFYICONDATAW data = IconData(window_);
  // The app has sounds of its own.
  data.uFlags = NIF_INFO;
  data.dwInfoFlags = NIIF_USER | NIIF_LARGE_ICON | NIIF_NOSOUND;
  data.hBalloonIcon = LoadAppIcon(SM_CXICON);
  StringCchCopyW(data.szInfoTitle, ARRAYSIZE(data.szInfoTitle), title.c_str());
  StringCchCopyW(data.szInfo, ARRAYSIZE(data.szInfo), text.c_str());
  Shell_NotifyIconW(NIM_MODIFY, &data);

  FLASHWINFO flash{sizeof(flash), window_, FLASHW_TRAY | FLASHW_TIMERNOFG, 3, 0};
  FlashWindowEx(&flash);
}

// -- the window ---------------------------------------------------------------

bool Desktop::ShowRunningApp() {
  // Lives as long as the process.
  CreateMutexW(nullptr, FALSE, L"TikTokIndirici.Running");
  if (GetLastError() != ERROR_ALREADY_EXISTS) return false;
  AllowSetForegroundWindow(ASFW_ANY);
  PostMessageW(HWND_BROADCAST, ShowMessage(), 0, 0);
  return true;
}

void Desktop::ShowFirst() {
  WINDOWPLACEMENT placement{};
  DWORD size = sizeof(placement);
  const bool known =
      RegGetValueW(HKEY_CURRENT_USER, kSettings, kPlacement, RRF_RT_REG_BINARY,
                   nullptr, &placement, &size) == ERROR_SUCCESS &&
      size == sizeof(placement) && placement.length == sizeof(placement) &&
      // That screen may be gone.
      MonitorFromRect(&placement.rcNormalPosition, MONITOR_DEFAULTTONULL);
  if (known) {
    if (placement.showCmd != SW_SHOWMAXIMIZED) placement.showCmd = SW_SHOWNORMAL;
    SetWindowPlacement(window_, &placement);
    return;
  }

  MONITORINFO screen{sizeof(screen)};
  GetMonitorInfoW(MonitorFromWindow(window_, MONITOR_DEFAULTTOPRIMARY), &screen);
  const RECT& work = screen.rcWork;
  const double scale = FlutterDesktopGetDpiForHWND(window_) / 96.0;
  const int room_x = work.right - work.left, room_y = work.bottom - work.top;
  const int width = std::min(static_cast<int>(kWidth * scale), room_x * 95 / 100);
  const int height =
      std::min(static_cast<int>(kHeight * scale), room_y * 95 / 100);
  SetWindowPos(window_, nullptr, work.left + (room_x - width) / 2,
               work.top + (room_y - height) / 2, width, height, SWP_NOZORDER);
  ShowWindow(window_, SW_SHOWNORMAL);
}

void Desktop::SavePlacement() {
  WINDOWPLACEMENT placement{sizeof(placement)};
  if (GetWindowPlacement(window_, &placement)) {
    RegSetKeyValueW(HKEY_CURRENT_USER, kSettings, kPlacement, REG_BINARY,
                    &placement, sizeof(placement));
  }
}

void Desktop::Show() {
  RemoveIcon();
  ShowWindow(window_, IsIconic(window_) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(window_);
}

void Desktop::Hide() {
  SavePlacement();
  AddIcon();
  ShowWindow(window_, SW_HIDE);
  if (!hidden_before_) {
    hidden_before_ = true;
    Notify(working_title_, working_text_);
  }
}

void Desktop::Quit() {
  quitting_ = true;
  // Flutter hears of it as well, and lets the Dart side end its processes first;
  // see main.dart. What is being downloaded goes on the next time.
  PostMessageW(window_, WM_CLOSE, 0, 0);
}

// -- the icon next to the clock -----------------------------------------------

void Desktop::AddIcon() {
  if (has_icon_) return;
  NOTIFYICONDATAW data = IconData(window_);
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  data.uCallbackMessage = kIconMessage;
  data.hIcon = LoadAppIcon(SM_CXSMICON);
  GetWindowTextW(window_, data.szTip, ARRAYSIZE(data.szTip));
  has_icon_ = Shell_NotifyIconW(NIM_ADD, &data);
  data.uVersion = NOTIFYICON_VERSION_4;
  Shell_NotifyIconW(NIM_SETVERSION, &data);
}

void Desktop::RemoveIcon() {
  if (!has_icon_) return;
  NOTIFYICONDATAW data = IconData(window_);
  Shell_NotifyIconW(NIM_DELETE, &data);
  has_icon_ = false;
}

void Desktop::ShowMenu() {
  HMENU menu = CreatePopupMenu();
  AppendMenuW(menu, MF_STRING, kOpen, open_.c_str());
  AppendMenuW(menu, MF_STRING, kQuit, quit_.c_str());
  SetMenuDefaultItem(menu, kOpen, FALSE);
  POINT cursor;
  GetCursorPos(&cursor);
  // Without this the menu would stay when the user clicks elsewhere.
  SetForegroundWindow(window_);
  const UINT chosen = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY,
                                     cursor.x, cursor.y, 0, window_, nullptr);
  DestroyMenu(menu);
  if (chosen == kOpen) Show();
  if (chosen == kQuit) Quit();
}

std::optional<LRESULT> Desktop::HandleMessage(UINT message, WPARAM wparam,
                                              LPARAM lparam) {
  if (message == ShowMessage()) {
    Show();
    return 0;
  }
  if (message == TaskbarCreatedMessage() && has_icon_) {
    has_icon_ = false;
    AddIcon();
    return 0;
  }
  switch (message) {
    case kIconMessage:
      switch (LOWORD(lparam)) {
        case NIN_SELECT:
        case NIN_KEYSELECT:
        case NIN_BALLOONUSERCLICK:
          Show();
          break;
        case WM_CONTEXTMENU:
          ShowMenu();
          break;
        case NIN_BALLOONTIMEOUT:
          if (IsWindowVisible(window_)) RemoveIcon();
          break;
      }
      return 0;

    case WM_ACTIVATE:
      if (LOWORD(wparam) != WA_INACTIVE && IsWindowVisible(window_)) {
        RemoveIcon();
      }
      break;

    case WM_CLOSE:
      if (working_ && !quitting_) {
        Hide();
        return 0;
      }
      SavePlacement();
      break;

    case WM_GETMINMAXINFO: {
      const double scale = FlutterDesktopGetDpiForHWND(window_) / 96.0;
      auto* limits = reinterpret_cast<MINMAXINFO*>(lparam);
      limits->ptMinTrackSize = {static_cast<LONG>(kMinWidth * scale),
                                static_cast<LONG>(kMinHeight * scale)};
      return 0;
    }

    case WM_DWMCOLORIZATIONCOLORCHANGED:
    case WM_SETTINGCHANGE:
      // Windows has other ideas about the colour of the title.
      if (dark_) SetDark(*dark_);
      break;
  }
  return std::nullopt;
}
