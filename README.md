# DS5Bridge

A macOS command-line tool that reads raw HID input from a Sony DualSense (PS5)
controller and drives system-level input events: mouse cursor movement,
clicks, scrolling, and system shortcuts.

No kernel extensions. Everything via IOKit/HID in user space plus
CGEvent/Accessibility APIs for output.

## Status

| Milestone | Description                          | Status      |
|-----------|--------------------------------------|-------------|
| 1         | Read + parse USB input reports       | In progress |
| 2         | Lightbar colour control              | Not started |
| 3         | Cursor / click via CGEvent           | Not started |

## Requirements

- macOS 13+ (Ventura or later recommended)
- Xcode Command Line Tools: `xcode-select --install`
- CMake 3.20+: `brew install cmake`
- Git (for FetchContent to download hidapi)

The build system fetches `hidapi` automatically via CMake FetchContent —
no separate install needed.

## Build

```bash
git clone <this repo>
cd DS5Bridge

# Configure (downloads hidapi on first run — takes ~30 s)
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug

# Compile
cmake --build build

# Run (plug in DualSense via USB first)
./build/ds5bridge
```

## Finding your DualSense product ID

The code hardcodes `0x0CE6` (standard DualSense).  If the app says
"DualSense not found", check the actual product ID:

```bash
# Use the bundled IOKit lister (compile it once):
clang -framework IOKit -framework CoreFoundation list_devices.c -o list_usb
./list_usb | grep -i "054c"

# Or use Apple's profiler:
system_profiler SPUSBDataType | grep -A 6 -i "dual"
```

Update `DualSenseDevice::PRODUCT_ID` in `src/dualsense/DualSenseDevice.h`.

## Project structure

```
DS5Bridge/
  CMakeLists.txt
  README.md
  list_devices.c            ← IOKit USB lister (standalone reference tool)
  src/
    main.cpp                ← Milestone 1: print loop to verify parsing
    dualsense/
      DualSenseReport.h     ← byte-offset constants + DualSenseState struct
      DualSenseDevice.h     ← class declaration
      DualSenseDevice.cpp   ← HID open/read/parse (heavily commented)
    mapping/
      CursorMapper.h        ← Milestone 3 stub
      CursorMapper.cpp      ← Milestone 3 stub
  docs/
    NOTES.md                ← USB vs BT format, byte-offset table, quirks
```

## Learning resources

- [IOKit Fundamentals](https://developer.apple.com/library/archive/documentation/DeviceDrivers/Conceptual/IOKitFundamentals/)
- [hidapi](https://github.com/libusb/hidapi) — the HID library used here
- [DualSense HID report reverse engineering](https://controllers.fandom.com/wiki/Sony_DualSense) — community wiki with byte tables
- [CGEvent reference](https://developer.apple.com/documentation/coregraphics/quartz_event_services)
