#include "../Sources/Swipe.h"
#include <assert.h>
#include <stdio.h>

static GestureState swipe;
static Contact a[4];
static double t;
static int cases;

static Gesture frame(size_t n, double delay) {
    t += delay;
    return gestureUpdate(&swipe, a, n, t);
}

static void begin(size_t n) {
    swipe = (GestureState){0};
    for (int i = 0; i < 4; i++) {
        a[i] = (Contact){.path = 12 + i, .phase = 3, .x = 0.2f + i * 0.15f, .y = 0.60f};
    }
    assert(!frame(n, 0.02));
}

static void move(size_t n, float dx, float dy) {
    for (size_t i = 0; i < n; i++) {
        a[i].x += dx;
        a[i].y += dy;
        a[i].phase = 4;
    }
    assert(!frame(n, 0.08));
}

static void release(bool expected) {
    assert(frame(0, 0.02) == (expected ? GestureScreenshot : GestureNone));
    assert(!frame(0, 0.02));
    cases++;
}

static void tap(double gap, Gesture expected) {
    assert(frame(1, gap) == GestureNone);
    assert(frame(3, 0.012) == GestureNone);
    assert(frame(2, 0.045) == GestureNone);
    assert(frame(0, 0.012) == expected);
    assert(frame(0, 0.01) == GestureNone);
    cases++;
}

static void checkDoubleTap(void) {
    begin(3); release(false);
    tap(0.08, GesturePaste);
    tap(0.08, GestureNone); // triple tap cannot paste twice
    tap(0.32, GesturePaste);
    begin(3); release(false); tap(0.42, GestureNone);
    begin(3); release(false); tap(0.001, GestureNone);
    begin(3); release(false);
    for (int i = 0; i < 3; i++) a[i].x += 0.18f;
    tap(0.09, GestureNone);
    begin(3); release(false);
    assert(!frame(1, 0.05)); release(false); tap(0.06, GestureNone);
    begin(3); assert(!frame(3, 0.20)); assert(!frame(0, 0.06)); tap(0.08, GestureNone);
    begin(3); move(3, 0, -0.07); move(3, 0, 0.07); release(false); tap(0.08, GestureNone);
    begin(3); assert(!frame(4, 0.04)); release(false); tap(0.08, GestureNone);
    begin(3); release(false);
    assert(!frame(3, 0.06)); move(3, 0, -0.22); release(true); tap(0.09, GestureNone);
    begin(3); a[2].x += 0.045f; assert(!frame(3, 0.05)); release(false); tap(0.09, GestureNone);
    begin(3); move(3, 0.007, -0.01); release(false);
    for (int i = 0; i < 3; i++) a[i].path += 30;
    tap(0.12, GesturePaste); // new contacts normally have new IDs
}

int main(void) {
    begin(3); move(3, 0, -0.20); release(true);
    begin(3); move(3, 0.03, -0.10); move(3, 0.01, -0.10);
    assert(!frame(2, 0.02)); assert(!frame(1, 0.02)); release(true);

    begin(1); assert(!frame(2, 0.02)); assert(!frame(3, 0.02));
    Contact swap = a[0]; a[0] = a[2]; a[2] = swap;
    move(3, -0.02, -0.18);
    for (int i = 0; i < 3; i++) a[i].phase = 5;
    assert(frame(3, 0.02) == GestureScreenshot); release(false);

    begin(1); move(1, 0, -0.30); release(false);
    begin(2); move(2, 0, -0.30); release(false);
    begin(3); move(3, 0, 0.30); release(false);
    begin(3); move(3, 0.25, -0.02); release(false);
    begin(3); move(3, -0.25, -0.20); release(false);
    begin(3); move(3, 0, -0.07); release(false);
    begin(3); release(false);
    begin(4); move(3, 0, -0.2); move(3, 0, -0.2); release(false);
    begin(3); move(3, 0, -0.2); assert(!frame(4, 0.01)); release(false);
    begin(3); move(3, 0, -0.2); move(3, 0, 0.19); release(false);
    begin(3); a[2].path = 80; move(3, 0, -0.2); release(false);
    begin(3); a[1].y += 0.25; move(3, 0, -0.25); release(false);
    begin(3); for (int i = 0; i < 12; i++) move(3, 0, -0.02); release(false);
    begin(2); assert(!frame(3, 0.25)); move(3, 0, -0.2); release(false);
    begin(3); move(3, 0, -0.20); assert(!frame(0, 0.50)); release(false);
    begin(3); move(3, 0, -0.20); release(true);
    assert(!frame(3, 0.10)); move(3, 0, -0.20); release(true);
    checkDoubleTap();
    printf("Passed %d gesture checks\n", cases);
}
