#include "core.hpp"

namespace app {

static std::wstring_view Trim(std::wstring_view s) {
    const auto blank = [](wchar_t c) { return c == L' ' || c == L'\t' || c == L'\r' || c == L'\n'; };
    while (!s.empty() && blank(s.front())) s.remove_prefix(1);
    while (!s.empty() && blank(s.back())) s.remove_suffix(1);
    return s;
}

std::wstring Greeting(std::wstring_view name) {
    const std::wstring_view n = Trim(name);
    if (n.empty()) return L"Type a name first.";
    return L"Hello, " + std::wstring(n) + L"!";
}

std::wstring CountText(int greetings) {
    if (greetings <= 0) return L"No greetings yet";
    return std::to_wstring(greetings) + (greetings == 1 ? L" greeting" : L" greetings");
}

bool WantsDark(std::wstring_view commandLine) {
    return commandLine.find(L"--dark") != std::wstring_view::npos;
}

}  // namespace app
