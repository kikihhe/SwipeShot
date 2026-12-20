#include "../Sources/Trackpad.h"
#include <stdio.h>

static void ignoreGesture(Gesture gesture) { (void)gesture; }

int main(void) {
    int n = startTrackpads(ignoreGesture);
    int restarted = startTrackpads(ignoreGesture);
    stopTrackpads();
    printf("Active multitouch devices: %d, after restart: %d\n", n, restarted);
    return n <= 0 || restarted != n;
}
