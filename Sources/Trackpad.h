#pragma once
#include "Swipe.h"
// Both lifecycle calls and the callback run on the main thread.
int startTrackpads(void (*onGesture)(Gesture));
void stopTrackpads(void);
