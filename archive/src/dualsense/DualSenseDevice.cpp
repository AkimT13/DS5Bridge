#include "DualSenseDevice.h"
#include <stdexcept>

// ─────────────────────────────────────────────────────────────────────────────
// Constructor — initialise hidapi, open the device
// ─────────────────────────────────────────────────────────────────────────────
DualSenseDevice::DualSenseDevice() {
    // hid_init() starts up the hidapi library.  On macOS this sets up the
    // IOHIDManager session used for all subsequent calls.  Must be called
    // exactly once before any other hidapi function.
    if (hid_init() != 0) {
        throw std::runtime_error("hidapi: hid_init() failed");
    }

    // hid_open() scans all connected HID devices and returns an opaque handle
    // to the first one matching vendor + product ID.  nullptr serial = any.
    // On macOS the IOHIDManager backend does the device enumeration.
    device_ = hid_open(VENDOR_ID, PRODUCT_ID, nullptr);

    if (!device_) {
        hid_exit();
        throw std::runtime_error(
            "DualSense not found (USB).\n"
            "  • Is the controller plugged in via a USB cable?\n"
            "  • Run:  ./list_usb | grep 054c  to find the real product ID.\n"
            "  • Then update PRODUCT_ID in DualSenseDevice.h."
        );
    }

    // We use hid_read_timeout() in poll() for a bounded wait, so leave the
    // device in blocking mode here (non-blocking = 0).
    hid_set_nonblocking(device_, 0);
}

// ─────────────────────────────────────────────────────────────────────────────
// Destructor
// ─────────────────────────────────────────────────────────────────────────────
DualSenseDevice::~DualSenseDevice() {
    if (device_) {
        hid_close(device_);
        device_ = nullptr;
    }
    hid_exit();
}

// ─────────────────────────────────────────────────────────────────────────────
// Move semantics — transfer ownership of the raw handle
// ─────────────────────────────────────────────────────────────────────────────
DualSenseDevice::DualSenseDevice(DualSenseDevice&& other) noexcept
    : device_(other.device_)
{
    other.device_ = nullptr;
}

DualSenseDevice& DualSenseDevice::operator=(DualSenseDevice&& other) noexcept {
    if (this != &other) {
        if (device_) hid_close(device_);
        device_       = other.device_;
        other.device_ = nullptr;
    }
    return *this;
}

// ─────────────────────────────────────────────────────────────────────────────
// poll() — read one report and return the parsed state
// ─────────────────────────────────────────────────────────────────────────────
std::optional<DualSenseState> DualSenseDevice::poll() {
    uint8_t buf[REPORT_SIZE] = {};

    // hid_read_timeout() blocks until:
    //   > 0  — got a report (number of bytes returned)
    //   = 0  — timed out with no data
    //   < 0  — permanent error (device disconnected, etc.)
    int n = hid_read_timeout(device_, buf, sizeof(buf), POLL_TIMEOUT_MS);

    if (n < 0) {
        throw std::runtime_error(
            "hid_read_timeout() failed — controller disconnected?"
        );
    }
    if (n == 0) {
        return std::nullopt;  // timeout: no new report in this window
    }

    return parseReport(buf, n);
}

// ─────────────────────────────────────────────────────────────────────────────
// parseReport() — all byte-twiddling in one place
//
// On macOS, IOHIDManager strips the 1-byte report ID (0x01) before giving
// data to the application.  So buf[0] here is the first payload byte —
// left stick X — NOT the report ID.
//
// If you see garbage (sticks at 0 at rest, buttons always pressed), the
// report ID might not be getting stripped.  Temporarily dump the first
// 20 bytes of buf and compare against the offset table in docs/NOTES.md.
// ─────────────────────────────────────────────────────────────────────────────
DualSenseState DualSenseDevice::parseReport(const uint8_t* buf, int /*len*/) {
    using namespace USBInput;

    DualSenseState s;

    // ── Analog sticks (offsets 0–3) ──────────────────────────────────────────
    // The hardware sends raw ADC values; 128 is nominal centre.
    // You'll see slight variation at rest (typically 124–132) due to
    // manufacturing tolerances — apply a ±8 deadzone before driving input.
    s.leftStickX  = buf[LX];
    s.leftStickY  = buf[LY];
    s.rightStickX = buf[RX];
    s.rightStickY = buf[RY];

    // ── Analog triggers (offsets 4–5) ────────────────────────────────────────
    s.l2 = buf[L2_ANALOG];
    s.r2 = buf[R2_ANALOG];

    // ── Buttons byte 1 (offset 7) ────────────────────────────────────────────
    // Bit layout (LSB first): Square Cross Circle Triangle L1 R1 L2dig R2dig
    // L2/R2 digital bits are set whenever the analog value crosses the
    // controller's own threshold (roughly > 0), not a fixed software value.
    const uint8_t b1 = buf[BTNS1];
    s.square    = (b1 & BTN1_SQUARE)   != 0;
    s.cross     = (b1 & BTN1_CROSS)    != 0;
    s.circle    = (b1 & BTN1_CIRCLE)   != 0;
    s.triangle  = (b1 & BTN1_TRIANGLE) != 0;
    s.l1        = (b1 & BTN1_L1)       != 0;
    s.r1        = (b1 & BTN1_R1)       != 0;
    s.l2Digital = (b1 & BTN1_L2)       != 0;
    s.r2Digital = (b1 & BTN1_R2)       != 0;

    // ── Buttons byte 2 (offset 8) ────────────────────────────────────────────
    // Bit layout: Create Options L3 R3 PS TouchpadClick Mute (reserved)
    const uint8_t b2 = buf[BTNS2];
    s.create       = (b2 & BTN2_CREATE)  != 0;
    s.options      = (b2 & BTN2_OPTIONS) != 0;
    s.l3           = (b2 & BTN2_L3)      != 0;
    s.r3           = (b2 & BTN2_R3)      != 0;
    s.ps           = (b2 & BTN2_PS)      != 0;
    s.touchpadClick = (b2 & BTN2_TPAD)   != 0;
    s.mute         = (b2 & BTN2_MUTE)    != 0;

    // ── D-pad hat switch (offset 9, low 4 bits) ──────────────────────────────
    // Value 8 = no direction.  Values 0–7 map to N / NE / E / SE / S / SW /
    // W / NW clockwise from north.  Diagonals are native — the controller
    // encodes them without us having to OR two bits together.
    s.dpad = buf[DPAD] & DPAD_MASK;

    // ── Gyroscope (offsets 15–20, three int16 LE values) ────────────────────
    // Each int16 is stored low-byte first (little-endian).  The cast to
    // int16_t reinterprets the combined 16-bit pattern as a signed value,
    // which gives us negative readings for motion in the opposite direction.
    s.gyroX = static_cast<int16_t>(buf[GYRO_X]   | (buf[GYRO_X+1]  << 8));
    s.gyroY = static_cast<int16_t>(buf[GYRO_Y]   | (buf[GYRO_Y+1]  << 8));
    s.gyroZ = static_cast<int16_t>(buf[GYRO_Z]   | (buf[GYRO_Z+1]  << 8));

    // ── Accelerometer (offsets 21–26, three int16 LE values) ────────────────
    s.accelX = static_cast<int16_t>(buf[ACCEL_X] | (buf[ACCEL_X+1] << 8));
    s.accelY = static_cast<int16_t>(buf[ACCEL_Y] | (buf[ACCEL_Y+1] << 8));
    s.accelZ = static_cast<int16_t>(buf[ACCEL_Z] | (buf[ACCEL_Z+1] << 8));

    // ── Touchpad finger 1 (offsets 32–35) ────────────────────────────────────
    //
    // The "active" flag in bit 7 of the first byte is inverted by hardware:
    //   bit7 = 0 → finger IS touching the pad
    //   bit7 = 1 → pad is empty / finger lifted
    //
    // X is a 12-bit value split across bytes [+1] and the low nibble of [+2].
    //   Take all 8 bits of [+1], then take bits[3:0] of [+2] and shift them
    //   left by 8 to fill the top 4 bits of the 12-bit result.
    //
    // Y is also 12 bits, split across the high nibble of [+2] and all of [+3].
    //   The high nibble of [+2] gives bits[3:0] of Y; [+3] gives bits[11:4].
    //   Shift [+3] up by 4 and OR with the high-nibble fragment.
    //
    const uint8_t* f1 = buf + TOUCH_FINGER1;
    s.finger1Active = (f1[0] & TOUCH_ACTIVE_BIT) == 0;
    s.finger1ID     = f1[0] & 0x7F;
    s.finger1X = static_cast<uint16_t>(f1[1])
               | (static_cast<uint16_t>(f1[2] & 0x0F) << 8);
    s.finger1Y = static_cast<uint16_t>(f1[2] >> 4)
               | (static_cast<uint16_t>(f1[3]) << 4);

    // Finger 2 (offset 36, same layout) — not stored yet; add when needed
    // for multi-touch gestures in a later milestone.

    return s;
}
