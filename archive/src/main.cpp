#include "dualsense/DualSenseDevice.h"
#include "dualsense/DualSenseReport.h"
#include <cstdio>
#include <csignal>

// ─────────────────────────────────────────────────────────────────────────────
// main.cpp — Milestone 1: read + parse + display
//
// Connects to the DualSense and prints parsed controller state to the terminal.
// All values refresh on a single line so you can watch them change in real
// time while pressing buttons and moving sticks.
//
// How to verify the parsing is correct:
//   • Sticks should read ~128 at rest; 0 or 255 at extremes.
//   • L2/R2 should read 0 at rest, 255 fully pressed.
//   • Each face button / shoulder button should light up exactly when pressed.
//   • D-pad should show N / NE / E / SE / S / SW / W / NW / -- correctly.
//   • Touchpad (X,Y) should track your finger; go blank when you lift it.
//
// If values look wrong (sticks at 0, buttons always on, etc.) the report ID
// may not be getting stripped.  Uncomment the rawHexDump() call in
// DualSenseDevice::parseReport() to see the raw bytes and compare against
// the offset table in docs/NOTES.md.
// ─────────────────────────────────────────────────────────────────────────────

static volatile bool g_running = true;

// Dump raw bytes — useful when calibrating offsets for the first time
static void rawHexDump(const uint8_t* buf, int count) {
    printf("raw: ");
    for (int i = 0; i < count; ++i) printf("%02X ", buf[i]);
    printf("\n");
}

static void printState(const DualSenseState& s) {
    // \r returns to column 0; \033[K erases to end of line.
    // Together they let us overwrite the same terminal line on every report
    // instead of scrolling the terminal endlessly.
    printf("\r\033[K");

    // ── Sticks ───────────────────────────────────────────────────────────────
    printf("LS(%3d,%3d) RS(%3d,%3d)  ",
           s.leftStickX, s.leftStickY, s.rightStickX, s.rightStickY);

    // ── Triggers ─────────────────────────────────────────────────────────────
    printf("L2:%3d R2:%3d  ", s.l2, s.r2);

    // ── Face buttons — show abbreviation when pressed, dash when not ─────────
    printf("[%s%s%s%s]  ",
           s.square   ? "SQ" : "--",
           s.cross    ? "X"  : "-",
           s.circle   ? "O"  : "-",
           s.triangle ? "T"  : "-");

    // ── Shoulders ────────────────────────────────────────────────────────────
    printf("L1:%d R1:%d  ", s.l1, s.r1);

    // ── D-pad ────────────────────────────────────────────────────────────────
    static const char* const kDpadNames[] = {
        "N","NE","E","SE","S","SW","W","NW","--"
    };
    const uint8_t di = (s.dpad <= 8) ? s.dpad : 8;
    printf("DPAD:%-2s  ", kDpadNames[di]);

    // ── Touchpad ─────────────────────────────────────────────────────────────
    if (s.finger1Active) {
        printf("TPAD(%4d,%4d)  ", s.finger1X, s.finger1Y);
    } else {
        printf("TPAD(----,----)  ");
    }
    printf("TCLICK:%d  ", s.touchpadClick);

    // ── System buttons ───────────────────────────────────────────────────────
    printf("PS:%d OPT:%d CREATE:%d MUTE:%d",
           s.ps, s.options, s.create, s.mute);

    fflush(stdout);
}

int main() {
    // Clean exit on Ctrl-C: set flag, let the poll loop finish naturally.
    // Using a lambda would require a cast to a plain function pointer, which
    // is not portable, so we use a named function via a local lambda capture.
    std::signal(SIGINT, [](int) { g_running = false; });

    printf("DS5Bridge — Milestone 1\n");
    printf("Opening DualSense  VID=0x%04X  PID=0x%04X\n",
           DualSenseDevice::VENDOR_ID, DualSenseDevice::PRODUCT_ID);

    DualSenseDevice ds;   // throws on failure; message explains next steps

    printf("Connected!  Move sticks / press buttons to verify parsing.\n");
    printf("Ctrl-C to quit.\n\n");

    while (g_running) {
        auto state = ds.poll();  // blocks up to POLL_TIMEOUT_MS ms
        if (state) {
            printState(*state);
        }
        // No explicit sleep: poll() already provides the ~20 ms cadence.
        // The DualSense sends at ~250 Hz, so hid_read_timeout returns
        // almost immediately every call; the timeout is just a safety net.
    }

    printf("\nExiting.\n");
    return 0;
}
