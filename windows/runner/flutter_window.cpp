#include "flutter_window.h"

#include <optional>
#include <dwmapi.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "osssync/window",
      &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "setDarkFrame") {
      const auto* dark = call.arguments() ? std::get_if<bool>(call.arguments()) : nullptr;
      if (!dark) {
        result->Error("invalid_argument", "Expected a boolean");
        return;
      }
      SetDarkFrame(*dark);
      result->Success();
      return;
    }
    if (call.method_name() != "prepareMaterial") {
      result->NotImplemented();
      return;
    }
    const auto* effect = call.arguments() ? std::get_if<std::string>(call.arguments()) : nullptr;
    if (!effect) {
      result->Error("invalid_argument", "Expected a window material");
      return;
    }
    // Clear the Windows 11 backdrop before switching to a different compositor effect.
    const int none = 1;
    DwmSetWindowAttribute(GetHandle(), 38, &none, sizeof(none));
    OSVERSIONINFOEXW version{};
    version.dwOSVersionInfoSize = sizeof(version);
    version.dwMajorVersion = 10;
    version.dwBuildNumber = *effect == "mica" ? 22000 : 17134;
    DWORDLONG mask = VerSetConditionMask(0, VER_MAJORVERSION, VER_GREATER_EQUAL);
    mask = VerSetConditionMask(mask, VER_BUILDNUMBER, VER_GREATER_EQUAL);
    const bool supported = (*effect != "mica" && *effect != "acrylic") ||
        VerifyVersionInfoW(&version, VER_MAJORVERSION | VER_BUILDNUMBER, mask);
    result->Success(flutter::EncodableValue(supported));
  });
  // Dart shows the window once the caption and stored startup settings are ready.
  return true;
}

void FlutterWindow::OnDestroy() {
  window_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
