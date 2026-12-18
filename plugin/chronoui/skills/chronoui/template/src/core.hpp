// core.hpp - the logic of __NAME__, with no UI, so the tests can call it.
// The window (main.cpp) only shows what these functions return.
#pragma once
#include <string>
#include <string_view>

namespace app {

// "Hello, Ada!"; an empty or all-blank name gets a prompt instead.
std::wstring Greeting(std::wstring_view name);

// "No greetings yet" / "1 greeting" / "3 greetings".
std::wstring CountText(int greetings);

// True when the command line asks for the dark theme (--dark).
bool WantsDark(std::wstring_view commandLine);

}  // namespace app
