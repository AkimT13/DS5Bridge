cmake_minimum_required(VERSION 3.20)
project(DS5Bridge LANGUAGES CXX)

# hidapi 0.14.0's CMakeLists.txt still says cmake_minimum_required(2.8.1),
# which newer CMake rejects unless we override the policy version floor.
# This tells CMake to accept sub-3.5 minimum declarations from dependencies.
set(CMAKE_POLICY_VERSION_MINIMUM 3.5)

# ── Language standard ────────────────────────────────────────────────────────
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# ── hidapi via FetchContent ──────────────────────────────────────────────────
# Why FetchContent instead of Homebrew?
#   - Self-contained: anyone can clone and build without a separate install step.
#   - Version-pinned: we control exactly which hidapi commit is used.
#   - Downside: first configure is slower (git clone + compile hidapi).
#     If build time becomes annoying, `brew install hidapi` and replace with
#     find_package(hidapi REQUIRED) or find_library(HIDAPI hidapi).
include(FetchContent)
FetchContent_Declare(
    hidapi
    GIT_REPOSITORY https://github.com/libusb/hidapi.git
    GIT_TAG        hidapi-0.14.0
)
FetchContent_MakeAvailable(hidapi)

# ── Apple system frameworks ──────────────────────────────────────────────────
# find_library locates .framework bundles in the macOS SDK and returns the
# full path (or an XCODE-style -framework flag), which we then pass to
# target_link_libraries below.
find_library(IOKIT_LIB            IOKit            REQUIRED)
find_library(COREFOUNDATION_LIB   CoreFoundation   REQUIRED)
find_library(APPSERVICES_LIB      ApplicationServices REQUIRED)

# ── Executable ───────────────────────────────────────────────────────────────
add_executable(ds5bridge
    src/main.cpp
    src/dualsense/DualSenseDevice.cpp
    src/mapping/CursorMapper.cpp
)

# Let all source files do `#include "dualsense/..."` and `#include "mapping/..."`
target_include_directories(ds5bridge PRIVATE src)

target_link_libraries(ds5bridge
    PRIVATE
    hidapi::hidapi          # hidapi CMake target (macOS → IOHIDManager backend)
    ${IOKIT_LIB}
    ${COREFOUNDATION_LIB}
    ${APPSERVICES_LIB}
)

# ── Helpful build-time message ───────────────────────────────────────────────
message(STATUS "DS5Bridge configured. Run: cmake --build . to compile.")
