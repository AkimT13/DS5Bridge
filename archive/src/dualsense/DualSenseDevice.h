#pragma once
#include "DualSenseReport.h"
#include <hidapi.h>
#include <optional>

// ─────────────────────────────────────────────────────────────────────────────
// DualSenseDevice
//
// RAII wrapper around a DualSense connected over USB.  Opens the HID device
// on construction; closes it on destruction.  No manual cleanup needed.
//
// Typical usage:
//
//   try {
//       DualSenseDevice ds;
//       while (running) {
//           if (auto s = ds.poll()) { /* use *s */ }
//       }
//   } catch (const std::runtime_error& e) {
//       fprintf(stderr, "Error: %s\n", e.what());
//   }
//
// Thread safety: NOT thread-safe.  Call poll() from one thread only.
// ─────────────────────────────────────────────────────────────────────────────
class DualSenseDevice {
public:
    // All PlayStation peripherals share Sony's vendor ID.
    static constexpr uint16_t VENDOR_ID  = 0x054C;

    // Standard DualSense product ID.
    // DualSense Edge (pro) uses 0x0DF2.
    // If the device isn't found, run:  ./list_usb | grep 054c
    // and update this constant to the actual PID shown.
    static constexpr uint16_t PRODUCT_ID = 0x0CE6;

    // USB full-speed HID input report size minus the report ID byte
    // (hidapi on macOS strips the report ID via IOHIDManager).
    static constexpr int REPORT_SIZE = 64;

    // How long poll() blocks waiting for a report (milliseconds).
    // 20 ms ≈ 50 Hz — plenty for cursor driving; the DualSense reports at
    // ~250 Hz over USB so in practice we get data immediately every call.
    static constexpr int POLL_TIMEOUT_MS = 20;

    // Opens the first DualSense found.  Throws std::runtime_error if hidapi
    // cannot initialise or no matching device is connected.
    explicit DualSenseDevice();

    // Closes the HID handle and shuts down hidapi.
    ~DualSenseDevice();

    // Non-copyable — we own a raw hid_device* handle.
    DualSenseDevice(const DualSenseDevice&)            = delete;
    DualSenseDevice& operator=(const DualSenseDevice&) = delete;

    // Move-constructible so it can be returned from a factory if needed.
    DualSenseDevice(DualSenseDevice&&)            noexcept;
    DualSenseDevice& operator=(DualSenseDevice&&) noexcept;

    // Blocks up to POLL_TIMEOUT_MS waiting for one report.
    // Returns the parsed state on success, nullopt on timeout.
    // Throws std::runtime_error on a permanent read error (device unplugged).
    std::optional<DualSenseState> poll();

    // ── Milestone 2 stub ─────────────────────────────────────────────────────
    // TODO: implement once Milestone 1 is verified on real hardware.
    // Sends output report 0x02 to set the lightbar colour.
    // void setLightbar(uint8_t r, uint8_t g, uint8_t b);

private:
    hid_device* device_ = nullptr;

    // All byte-offset parsing lives here.  Static so it can't accidentally
    // touch device state — it's a pure bytes-in / struct-out function.
    static DualSenseState parseReport(const uint8_t* buf, int len);
};
