// check.hpp - the smallest test harness that works: CHECK(expr) records a
// failure with file and line, CHECK_EQ(a, b) also prints both values, and
// main() returns CheckResult() (0 = all passed). No framework to install.
#pragma once
#include <iostream>

namespace check {
inline int& Failures() { static int n = 0; return n; }
inline int& Count() { static int n = 0; return n; }
}  // namespace check

#define CHECK(expr)                                                                       \
    do {                                                                                  \
        ++check::Count();                                                                 \
        if (!(expr)) {                                                                    \
            ++check::Failures();                                                          \
            std::cerr << __FILE__ << ":" << __LINE__ << ": CHECK failed: " #expr "\n";    \
        }                                                                                 \
    } while (0)

#define CHECK_EQ(a, b)                                                                    \
    do {                                                                                  \
        ++check::Count();                                                                 \
        const auto& va_ = (a);                                                            \
        const auto& vb_ = (b);                                                            \
        if (!(va_ == vb_)) {                                                              \
            ++check::Failures();                                                          \
            std::cerr << __FILE__ << ":" << __LINE__ << ": CHECK_EQ failed: " #a " == " #b \
                      << "\n    got: " << va_ << "\n    expected: " << vb_ << "\n";        \
        }                                                                                 \
    } while (0)

inline int CheckResult() {
    std::cout << (check::Count() - check::Failures()) << "/" << check::Count() << " checks passed\n";
    return check::Failures() == 0 ? 0 : 1;
}
