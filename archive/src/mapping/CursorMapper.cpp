#include "CursorMapper.h"

// ─────────────────────────────────────────────────────────────────────────────
// CursorMapper.cpp — Milestone 3 (NOT YET IMPLEMENTED)
//
// When the time comes, this file will use:
//   #include <ApplicationServices/ApplicationServices.h>
//   CGEventRef   CGEventCreateMouseEvent(...)
//   void         CGEventPost(CGEventTapLocation, CGEventRef)
//   bool         AXIsProcessTrustedWithOptions(CFDictionaryRef)
//
// Steps to implement:
//   1. At app startup call AXIsProcessTrustedWithOptions() to check if
//      Accessibility permission is granted.  If not, print a message and
//      possibly open System Settings automatically with:
//        [[NSWorkspace sharedWorkspace] openURL:
//          [NSURL URLWithString:@"x-apple.systempreferences:
//           com.apple.preference.security?Privacy_Accessibility"]]
//      (or do it via 'open' shell command from C++).
//
//   2. In updateTouchPosition():
//      a. Compute delta from (lastX_, lastY_) to (x, y).
//      b. Multiply by sensitivity_ to get screen pixels to move.
//      c. CGGetLastMouseDelta() or just track absolute CGEventGetLocation
//         of last event to find current cursor position.
//      d. Build a new position and call:
//           CGEventRef evt = CGEventCreateMouseEvent(
//               nullptr, kCGEventMouseMoved,
//               CGPointMake(newX, newY),
//               kCGMouseButtonLeft);
//           CGEventPost(kCGHIDEventTap, evt);
//           CFRelease(evt);
//
//   3. In postLeftClick():
//      Post kCGEventLeftMouseDown then kCGEventLeftMouseUp at current pos.
// ─────────────────────────────────────────────────────────────────────────────

void CursorMapper::updateTouchPosition(uint16_t x, uint16_t y) {
    // TODO (Milestone 3): compute delta, post CGEvent mouse move
    (void)x; (void)y;  // suppress unused-parameter warnings for now
    lastX_ = x;
    lastY_ = y;
    hasLastPosition_ = true;
}

void CursorMapper::fingerLifted() {
    // TODO (Milestone 3): reset delta baseline so next touch starts fresh
    hasLastPosition_ = false;
}

void CursorMapper::postLeftClick() {
    // TODO (Milestone 3): CGEventLeftMouseDown + CGEventLeftMouseUp
}
