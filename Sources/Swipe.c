#include "Swipe.h"
#include <math.h>

static Gesture finishGesture(GestureState *s, double now) {
    if (!s->active && !s->blocked) return GestureNone; // duplicate idle frame
    Gesture result = GestureNone;
    Tap pending = {0};
    if (!s->blocked && s->ready) {
        result = GestureScreenshot;
    } else if (!s->blocked && s->tapPossible && now - s->first <= 0.24) {
        Tap tap = {.released = now};
        for (int i = 0; i < 3; i++) {
            tap.x += s->start[i].x / 3;
            tap.y += s->start[i].y / 3;
        }
        double gap = s->first - s->previous.released;
        if (s->previous.released > 0 && gap >= 0.025 && gap <= 0.36 &&
            fabsf(tap.x - s->previous.x) <= 0.10f && fabsf(tap.y - s->previous.y) <= 0.15f) {
            result = GesturePaste;
        } else {
            pending = tap;
        }
    }
    *s = (GestureState){.previous = pending, .last = now};
    return result;
}

Gesture gestureUpdate(GestureState *s, const Contact *frame, size_t count, double now) {
    // Recover if sleep or a device interruption swallowed the final frame.
    if (now < s->last || ((s->active || s->blocked) && now - s->last > 0.30)) {
        *s = (GestureState){0};
    }
    s->last = now;

    const Contact *down[3];
    size_t n = 0;
    for (size_t i = 0; i < count; ++i) {
        const Contact *c = &frame[i];
        if (c->phase != 3 && c->phase != 4) continue; // make touch / touching
        if (n == 3 || !isfinite(c->x) || !isfinite(c->y)) {
            s->blocked = true;
            return GestureNone;
        }
        down[n++] = c;
    }

    // Wait for lift so a fourth finger or a change of direction cancels the shot.
    if (!n) return finishGesture(s, now);
    if (s->blocked) return GestureNone;
    if (!s->active) {
        s->first = now;
        s->active = true;
    }
    if (now - s->first > 0.75 || (!s->tracking && now - s->first > 0.18)) {
        s->blocked = true;
        return GestureNone;
    }
    if (n < 3) return GestureNone;

    if (!s->tracking) {
        for (size_t i = 0; i < 3; i++) {
            s->start[i] = (Finger){down[i]->path, down[i]->x, down[i]->y};
        }
        s->tracking = true;
        s->tapPossible = now - s->first <= 0.10;
        return GestureNone;
    }

    // Frame order can change. Match the same three contacts and require
    // every finger to travel down, so scrolling and pinching do not qualify.
    float total = 0;
    bool downward = true;
    s->ready = false;
    for (size_t i = 0; i < 3; i++) {
        const Finger *start = &s->start[i];
        size_t j = 0;
        while (j < 3 && down[j]->path != start->path) ++j;
        if (j == 3) {
            s->blocked = true;
            return GestureNone;
        }
        float dy = start->y - down[j]->y;
        float dx = fabsf(down[j]->x - start->x);
        // A drag that returns to its starting point is still not a tap.
        if (dx > 0.035f || fabsf(dy) > 0.055f) s->tapPossible = false;
        if (dy < -0.065f || (dx > 0.08f && dx > dy)) {
            s->blocked = true;
            return GestureNone;
        }
        if (dy < 0.09f || dy < 1.8f * dx) downward = false;
        total += dy;
    }
    s->ready = downward && total >= 3 * 0.15f;
    return GestureNone;
}
