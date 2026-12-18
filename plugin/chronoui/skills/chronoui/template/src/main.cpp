// main.cpp - the window of __NAME__ (ChronoUI virtual widgets).
//
// One VirtualWindow; the widgets are C++ objects it draws and routes input to.
// The same source builds on Windows (Direct2D) and Linux (SDL2 + Cairo, through
// ChronoUI's platform headers). Start from here: add widgets in wWinMain, place
// them in layout(), keep the logic in core.cpp.
//
//   __NAME__ [--dark]
#include <windows.h>

#include <string>

#include "VControls.hpp"
#include "VDraw.hpp"
#include "VirtualChat.hpp"
#include "VirtualWidget.hpp"
#include "core.hpp"
#include "version.h"

using namespace ChronoUI;

int WINAPI wWinMain(HINSTANCE hInstance, HINSTANCE, PWSTR cmdLine, int) {
    ChronoControllerImpl::Instance();  // the D2D / DWrite / WIC factories
    vtheme::SetDark(app::WantsDark(cmdLine ? cmdLine : L""));

    VirtualWindow win;
    if (!win.Create(hInstance, L"__NAME__", 640, 400)) return 1;
    win.SetBackground(vtheme::Current().window);
    HWND hwnd = win.GetHWND();
    auto repaint = [hwnd] { InvalidateRect(hwnd, NULL, FALSE); };

    // Colours come from the theme at draw time (no literal greys): a theme
    // switch is vtheme::SetDark() + SetBackground() + a repaint.
    auto* title = win.Add<VLabel>();
    title->Text(L"__NAME__").FontSize(24.0f);
    auto* subtitle = win.Add<VLabel>();
    subtitle->Text(L"A ChronoUI app. Type a name and press Enter or Greet.").FontSize(13.0f).Muted(true);

    auto* input = win.Add<VChatInput>();
    input->SetPlaceholder(L"Your name").SetSingleLine(true);
    auto* greet = win.Add<VButton>();
    greet->Text(L"Greet");

    auto* answer = win.Add<VLabel>();
    answer->Text(L" ").FontSize(18.0f);
    auto* count = win.Add<VLabel>();
    count->Text(app::CountText(0)).FontSize(12.0f).Muted(true);

    auto* darkLabel = win.Add<VLabel>();
    darkLabel->Text(L"Dark theme").FontSize(12.0f).Muted(true);
    auto* dark = win.Add<VToggle>();
    dark->Set(vtheme::IsDark());

    auto* footer = win.Add<VLabel>();
    footer->Text(L"v" APP_VERSION_W).FontSize(11.0f).Muted(true);

    int greetings = 0;
    auto sayHello = [&](const std::wstring& name) {
        answer->Text(app::Greeting(name));
        if (name.find_first_not_of(L" \t") != std::wstring::npos) count->Text(app::CountText(++greetings));
        repaint();
    };
    input->OnSubmit([&](const std::wstring& text) { sayHello(text); });  // Enter (clears the box)
    greet->OnClick([&] {
        sayHello(input->GetText());
        input->SetText(L"");
        win.SetFocusWidget(input);
    });
    dark->OnChange([&](bool on) {
        vtheme::SetDark(on);
        win.SetBackground(vtheme::Current().window);
        repaint();
    });

    auto layout = [&] {
        RECT rc;
        GetClientRect(hwnd, &rc);
        const float W = static_cast<float>(rc.right), H = static_cast<float>(rc.bottom);
        const float x = 32.0f, w = W - 64.0f;
        title->SetBounds(vd::Rect(x, 28.0f, w, 34.0f));
        subtitle->SetBounds(vd::Rect(x, 66.0f, w, 20.0f));
        input->SetBounds(vd::Rect(x, 110.0f, w - 132.0f, 40.0f));
        greet->SetBounds(vd::Rect(x + w - 120.0f, 110.0f, 120.0f, 40.0f));
        answer->SetBounds(vd::Rect(x, 172.0f, w, 30.0f));
        count->SetBounds(vd::Rect(x, 206.0f, w, 20.0f));
        dark->SetBounds(vd::Rect(x, H - 46.0f, 44.0f, 24.0f));
        darkLabel->SetBounds(vd::Rect(x + 56.0f, H - 46.0f, 160.0f, 24.0f));
        footer->SetBounds(vd::Rect(W - 132.0f, H - 44.0f, 100.0f, 20.0f));
        repaint();
    };
    win.OnResize(layout);
    layout();
    win.SetFocusWidget(input);
    return win.RunMessageLoop();
}
