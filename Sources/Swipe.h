#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// MultitouchSupport contact frame on 64-bit macOS. Only read the path,
// phase and normalized position. Positive y points towards the keyboard.
typedef struct {
    uint8_t reserved[16];
    int32_t path, phase;
    uint8_t unused[8];
    float x, y;
    uint8_t tail[56];
} Contact;
_Static_assert(sizeof(Contact) == 96 && offsetof(Contact, x) == 32, "Contact layout");

typedef struct {
    int32_t path;
    float x, y;
} Finger;

typedef enum { GestureNone, GestureScreenshot, GesturePaste } Gesture;

typedef struct {
    double released;
    float x, y;
} Tap;

typedef struct {
    Finger start[3];
    double first, last;
    bool active, tracking, blocked, ready, tapPossible;
    Tap previous;
} GestureState;

Gesture gestureUpdate(GestureState *state, const Contact *frame, size_t count, double seconds);
