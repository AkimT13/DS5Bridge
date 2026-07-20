#pragma once
#include <cstdint>

// ─────────────────────────────────────────────────────────────────────────────
// DualSenseReport.h
//
// Byte-offset constants and the DualSenseState struct for the DualSense USB
// HID input report.
//
// CONNECTION TYPE MATTERS — there are two completely different report formats:
//
//   USB (report ID 0x01)
//     hidapi on macOS uses the IOHIDManager backend, which strips the report
//     ID before handing bytes to the caller.  So buf[0] from hid_read() is
//     the first *payload* byte — left stick X — not the report ID.
//     All offsets below assume this macOS/USB layout.
//
//   Bluetooth (report ID 0x31)
//     The report ID is NOT stripped; it appears as buf[0].  Payload data is
//     offset by ~2 bytes, and every report ends with a 4-byte CRC32.
//     TODO: Bluetooth is not implemented yet.  When adding it, check buf[0]
//     to detect which format arrived, then parse from the correct base offset.
//     See docs/NOTES.md for the full BT layout.
//
// Linux / Windows note:
//   hidapi-libusb does NOT strip the report ID, so on those platforms you
//   would add 1 to every offset defined below.  The quickest way to check:
//   print buf[0] at rest — on macOS it should be ~128 (stick centre);
//   on Linux/Windows it would be 0x01 (the report ID).
// ─────────────────────────────────────────────────────────────────────────────

namespace USBInput {

// ── Analog axes (uint8, 0 = min, 128 = centre, 255 = max) ────────────────────
constexpr int LX        = 0;   // Left  stick X  (0=left,  255=right)
constexpr int LY        = 1;   // Left  stick Y  (0=up,    255=down)
constexpr int RX        = 2;   // Right stick X
constexpr int RY        = 3;   // Right stick Y
constexpr int L2_ANALOG = 4;   // L2 trigger (0=released, 255=fully pressed)
constexpr int R2_ANALOG = 5;   // R2 trigger

// ── Sequence counter (uint8, wraps 0–255) ────────────────────────────────────
// The controller increments this with every report.  If you see a gap (e.g.
// counter jumps from 3 to 5) a report was dropped by the OS or USB stack.
constexpr int COUNTER   = 6;

// ── Buttons byte 1 (offset 7) ────────────────────────────────────────────────
// One bit per button.  Bit = 1 → button is pressed.
constexpr int     BTNS1          = 7;
constexpr uint8_t BTN1_SQUARE    = 1 << 0;
constexpr uint8_t BTN1_CROSS     = 1 << 1;  // the X / confirm button
constexpr uint8_t BTN1_CIRCLE    = 1 << 2;
constexpr uint8_t BTN1_TRIANGLE  = 1 << 3;
constexpr uint8_t BTN1_L1        = 1 << 4;
constexpr uint8_t BTN1_R1        = 1 << 5;
constexpr uint8_t BTN1_L2        = 1 << 6;  // digital echo of L2_ANALOG > 0
constexpr uint8_t BTN1_R2        = 1 << 7;  // digital echo of R2_ANALOG > 0

// ── Buttons byte 2 (offset 8) ────────────────────────────────────────────────
constexpr int     BTNS2          = 8;
constexpr uint8_t BTN2_CREATE    = 1 << 0;  // "Share" on older DualShock 4
constexpr uint8_t BTN2_OPTIONS   = 1 << 1;
constexpr uint8_t BTN2_L3        = 1 << 2;  // left  stick click
constexpr uint8_t BTN2_R3        = 1 << 3;  // right stick click
constexpr uint8_t BTN2_PS        = 1 << 4;  // PS / Home button
constexpr uint8_t BTN2_TPAD      = 1 << 5;  // whole touchpad physically clicked
constexpr uint8_t BTN2_MUTE      = 1 << 6;  // microphone mute button

// ── D-pad / hat switch (offset 9, lower nibble) ──────────────────────────────
// The D-pad is NOT four independent bits.  It reports a single 4-bit value
// representing a compass direction.  This allows the controller to report
// diagonal presses natively (e.g. Up+Right → NE = 1) without any logic on
// our end.  Value 8 means no direction is currently held.
constexpr int     DPAD      = 9;
constexpr uint8_t DPAD_MASK = 0x0F;  // only low 4 bits are the hat value
constexpr uint8_t DPAD_N    = 0;
constexpr uint8_t DPAD_NE   = 1;
constexpr uint8_t DPAD_E    = 2;
constexpr uint8_t DPAD_SE   = 3;
constexpr uint8_t DPAD_S    = 4;
constexpr uint8_t DPAD_SW   = 5;
constexpr uint8_t DPAD_W    = 6;
constexpr uint8_t DPAD_NW   = 7;
constexpr uint8_t DPAD_NONE = 8;

// ── IMU (gyroscope + accelerometer) ──────────────────────────────────────────
// Each axis is a signed 16-bit little-endian integer stored across two
// consecutive bytes.  Reconstruct with:
//   int16_t val = static_cast<int16_t>(buf[OFF] | (buf[OFF+1] << 8))
// Gyro units are approximately 1/1000 rad/s per LSB (varies by firmware).
constexpr int GYRO_X  = 15;
constexpr int GYRO_Y  = 17;
constexpr int GYRO_Z  = 19;
constexpr int ACCEL_X = 21;
constexpr int ACCEL_Y = 23;
constexpr int ACCEL_Z = 25;

// ── Touchpad ──────────────────────────────────────────────────────────────────
// The touchpad supports two simultaneous fingers.  Each finger uses 4 bytes:
//
//   [base+0]  bit7 = 0 → finger IS active (the flag is inverted by hardware!)
//             bits[6:0] = touch ID — increments each time a finger lifts and
//             re-touches, so you can distinguish tap-tap from hold
//   [base+1]  X[7:0]   (low 8 bits of 12-bit X)
//   [base+2]  X[11:8] in bits[3:0]   (top 4 bits of X, packed with low Y)
//             Y[3:0]  in bits[7:4]   (low 4 bits of 12-bit Y)
//   [base+3]  Y[11:4]  (high 8 bits of Y, giving bits 4–11)
//
// Decoding:
//   X = buf[base+1] | ((buf[base+2] & 0x0F) << 8)   → 0–1919
//   Y = (buf[base+2] >> 4) | (buf[base+3] << 4)     → 0–1079
constexpr int     TOUCH_FINGER1    = 32;
constexpr int     TOUCH_FINGER2    = 36;
constexpr uint8_t TOUCH_ACTIVE_BIT = 0x80;  // 0 = finger touching, 1 = lifted

} // namespace USBInput

// ─────────────────────────────────────────────────────────────────────────────
// DualSenseState — all fields decoded from one input report
// ─────────────────────────────────────────────────────────────────────────────
struct DualSenseState {
    // ── Analog sticks ────────────────────────────────────────────────────────
    // Raw 8-bit value; centre is nominally 128 but hardware tolerance means
    // you'll see 124–132 at rest.  Apply a deadzone before using for input.
    uint8_t leftStickX  = 128;
    uint8_t leftStickY  = 128;
    uint8_t rightStickX = 128;
    uint8_t rightStickY = 128;

    // ── Triggers ─────────────────────────────────────────────────────────────
    uint8_t l2 = 0;   // 0 = released, 255 = fully pressed
    uint8_t r2 = 0;

    // ── Face buttons ─────────────────────────────────────────────────────────
    bool square   = false;
    bool cross    = false;
    bool circle   = false;
    bool triangle = false;

    // ── Shoulder buttons ─────────────────────────────────────────────────────
    bool l1        = false;
    bool r1        = false;
    bool l2Digital = false;  // digital threshold version of l2 analog
    bool r2Digital = false;

    // ── System buttons ───────────────────────────────────────────────────────
    bool create  = false;
    bool options = false;
    bool l3      = false;   // left  stick click
    bool r3      = false;   // right stick click
    bool ps      = false;
    bool mute    = false;

    // ── D-pad ────────────────────────────────────────────────────────────────
    uint8_t dpad = USBInput::DPAD_NONE;  // use USBInput::DPAD_* to interpret

    // ── Touchpad ─────────────────────────────────────────────────────────────
    bool     touchpadClick = false;
    bool     finger1Active = false;
    uint16_t finger1X      = 0;  // 0–1919
    uint16_t finger1Y      = 0;  // 0–1079
    uint8_t  finger1ID     = 0;  // increments on each new contact

    // ── IMU ──────────────────────────────────────────────────────────────────
    int16_t gyroX  = 0;
    int16_t gyroY  = 0;
    int16_t gyroZ  = 0;
    int16_t accelX = 0;
    int16_t accelY = 0;
    int16_t accelZ = 0;
};
