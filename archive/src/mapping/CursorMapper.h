#pragma once
#include <cstdint>

// ─────────────────────────────────────────────────────────────────────────────
// CursorMapper — Milestone 3 stub
//
// This class will translate DualSense touchpad deltas into CGEvent mouse
// moves/clicks so the controller can drive the macOS cursor.
//
// ── Accessibility permission required ────────────────────────────────────────
// CGEvent mouse-move posting requires that your process is granted
// Accessibility permission.  Without it, CGEventPost() will silently fail.
//
// To grant permission:
//   System Settings → Privacy & Security → Accessibility → add ds5bridge
//
// main.cpp should call AXIsProcessTrustedWithOptions() at startup and print
// a prompt if the permission is missing.  See the TODO in CursorMapper.cpp.
// ─────────────────────────────────────────────────────────────────────────────

class CursorMapper {
public:
    CursorMapper() = default;

    // Feed a touchpad finger position (absolute, 0–1919 x 0–1079).
    // Internally computes delta from last position and moves the cursor.
    // TODO (Milestone 3): implement with CGEventCreateMouseEvent + CGEventPost
    void updateTouchPosition(uint16_t x, uint16_t y);

    // Called when the finger lifts; resets the delta baseline.
    // TODO (Milestone 3): implement
    void fingerLifted();

    // Post a left-click event at the current cursor position.
    // TODO (Milestone 3): implement with kCGEventLeftMouseDown / Up
    void postLeftClick();

private:
    bool     hasLastPosition_ = false;
    uint16_t lastX_ = 0;
    uint16_t lastY_ = 0;

    // Sensitivity: touchpad pixels per screen pixel.  Tune this once the
    // gesture pipeline is wired up.
    float sensitivity_ = 1.5f;
};
