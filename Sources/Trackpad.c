#include "Trackpad.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <pthread.h>
#include <time.h>

typedef const void *Device;
typedef void (*FrameHandler)(Device, const Contact *, size_t, double, size_t);

static CFArrayRef (*createList)(void);
static void (*dimensions)(Device, int *, int *);
static bool (*isRunning)(Device);
static void (*addCallback)(Device, FrameHandler);
static void (*removeCallback)(Device, FrameHandler);
static void (*start)(Device, int);
static void (*stop)(Device);

static bool loadFramework(void) {
    static void *lib;
    if (!lib) lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LOCAL | RTLD_NOW);
    if (!lib) return false;
    createList = dlsym(lib, "MTDeviceCreateList");
    dimensions = dlsym(lib, "MTDeviceGetSensorDimensions");
    isRunning = dlsym(lib, "MTDeviceIsRunning");
    addCallback = dlsym(lib, "MTRegisterContactFrameCallback");
    removeCallback = dlsym(lib, "MTUnregisterContactFrameCallback");
    start = dlsym(lib, "MTDeviceStart");
    stop = dlsym(lib, "MTDeviceStop");
    return createList && dimensions && isRunning && addCallback && removeCallback && start && stop;
}

static CFArrayRef devices;
static struct { Device device; GestureState state; } pads[8];
static int padCount;
static void (*action)(Gesture);
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;

static void handleFrame(Device device, const Contact *frame, size_t count,
                        double timestamp, size_t sequence) {
    (void)timestamp;
    (void)sequence;
    if (count > 32 || (!frame && count)) return;
    double now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9;
    pthread_mutex_lock(&lock);
    for (int i = 0; i < padCount; i++) {
        if (pads[i].device != device) continue;
        Gesture gesture = gestureUpdate(&pads[i].state, frame, count, now);
        if (gesture != GestureNone) {
            void (*callback)(Gesture) = action;
            dispatch_async(dispatch_get_main_queue(), ^{ callback(gesture); });
        }
        break;
    }
    pthread_mutex_unlock(&lock);
}

void stopTrackpads(void) {
    // Unregister outside the lock. The driver can wait for a pending frame.
    pthread_mutex_lock(&lock);
    int n = padCount;
    padCount = 0;
    pthread_mutex_unlock(&lock);
    for (int i = 0; i < n; i++) {
        removeCallback(pads[i].device, handleFrame);
        stop(pads[i].device);
    }
    if (devices) CFRelease(devices);
    devices = NULL;
}

int startTrackpads(void (*onGesture)(Gesture)) {
    stopTrackpads();
    if (!loadFramework()) return -1;
    devices = createList();
    if (!devices) return 0;
    for (CFIndex i = 0; i < CFArrayGetCount(devices) && padCount < 8; i++) {
        Device device = CFArrayGetValueAtIndex(devices, i);
        int rows = 0, columns = 0;
        dimensions(device, &rows, &columns);
        if (rows < 10 || columns < 10) continue; // skip narrow sensors like Touch Bar
        addCallback(device, handleFrame);
        start(device, 0);
        if (!isRunning(device)) {
            removeCallback(device, handleFrame);
            stop(device);
            continue;
        }
        pthread_mutex_lock(&lock);
        action = onGesture;
        pads[padCount].device = device;
        pads[padCount].state = (GestureState){0};
        padCount++;
        pthread_mutex_unlock(&lock);
    }
    return padCount;
}
