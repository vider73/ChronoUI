// test_core.cpp - tests for core.hpp (the logic, no window). Run with ctest.
#include "check.hpp"
#include "core.hpp"

int main() {
    CHECK(app::Greeting(L"Ada") == L"Hello, Ada!");
    CHECK(app::Greeting(L"  Ada \t") == L"Hello, Ada!");
    CHECK(app::Greeting(L"") == L"Type a name first.");
    CHECK(app::Greeting(L"   ") == L"Type a name first.");
    CHECK(app::Greeting(L"Zoë") == L"Hello, Zoë!");

    CHECK(app::CountText(0) == L"No greetings yet");
    CHECK(app::CountText(1) == L"1 greeting");
    CHECK(app::CountText(3) == L"3 greetings");

    CHECK(app::WantsDark(L"--dark"));
    CHECK(!app::WantsDark(L""));
    return CheckResult();
}
