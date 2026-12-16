#include "TrackpadBridge.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <pthread.h>
#include <math.h>
#include <string.h>

// Undocumented ABI: isolated here, never linked as a private SDK framework.
// Only the first contact is read; no reliance on an array stride.
typedef void (*MTFrame)(void *, const void *, size_t, double, size_t);
typedef void *(*MTCreate)(void);
typedef void (*MTRegister)(void *, MTFrame);
typedef int32_t (*MTStart)(void *, int);
typedef bool (*MTIsRunning)(void *);
static void *device;
static void *mt_handle;
static MTStart start_fn;
static MTIsRunning running_fn;
static bool started;
static PDFrameCallback sink;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static const char *last_error = "Trackpad listener has not started.";

static void frame(void *sender, const void *data, size_t raw_count, double time, size_t frame_number) {
    (void)sender; (void)time; (void)frame_number;
    pthread_mutex_lock(&lock);
    if (!sink) { pthread_mutex_unlock(&lock); return; }
    int32_t count = raw_count > 1 ? 2 : (int32_t)raw_count;
    int32_t id = 0, state = 0;
    float x = 0, y = 0;
    if (count == 1 && data) {
        const unsigned char *bytes = data;
        memcpy(&id, bytes + 16, sizeof(id));
        memcpy(&state, bytes + 20, sizeof(state));
        memcpy(&x, bytes + 32, sizeof(x));
        memcpy(&y, bytes + 36, sizeof(y));
        // States 4 and 5 are make-touch/touching; break/hover are not active.
        if (state != 4 && state != 5) count = 0;
        else if (!isfinite(x) || !isfinite(y) || x < 0 || x > 1 || y < 0 || y > 1) count = 2;
    } else if (count == 1) count = 2;
    sink(count, id, x, y);
    pthread_mutex_unlock(&lock);
}
int pd_start(PDFrameCallback callback) {
    if (!callback) return 0;
    if (!device) {
        if (!mt_handle) mt_handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY | RTLD_LOCAL);
        if (!mt_handle) { last_error = "MultitouchSupport is unavailable."; return 0; }
        MTCreate create = (MTCreate)dlsym(mt_handle, "MTDeviceCreateDefault");
        MTRegister reg = (MTRegister)dlsym(mt_handle, "MTRegisterContactFrameCallback");
        start_fn = (MTStart)dlsym(mt_handle, "MTDeviceStart");
        running_fn = (MTIsRunning)dlsym(mt_handle, "MTDeviceIsRunning");
        if (!create || !reg || !start_fn) {
            last_error = "Trackpad framework ABI is unsupported."; return 0;
        }
        device = create();
        if (!device) { last_error = "No default multitouch trackpad was found."; return 0; }
        reg(device, frame);
    }
    // A single registration per process avoids undocumented stop/unregister races.
    // On pause we detach the consumer; on wake we restart only if needed.
    if (!started || (running_fn && !running_fn(device))) {
        int32_t result = start_fn(device, 0);
        started = result == 0 || (running_fn && running_fn(device));
        if (!started) { last_error = "Trackpad could not start. Quit and reopen PadDial."; return 0; }
    }
    pthread_mutex_lock(&lock);
    sink = callback;
    pthread_mutex_unlock(&lock);
    last_error = "";
    return 1;
}
void pd_stop(void) {
    pthread_mutex_lock(&lock);
    sink = NULL;
    pthread_mutex_unlock(&lock);
    // The device and framework remain registered for this process lifetime.
    // The OS reclaims both at exit. Paused callbacks immediately return.
}
const char *pd_last_error(void) { return last_error; }

// Apple Silicon internal display brightness, via optional private symbols.
// No screen overlay or fake backlight. Failure is returned to the caller.
#include <CoreGraphics/CoreGraphics.h>
typedef int (*BrightnessGet)(CGDirectDisplayID, float *);
typedef int (*BrightnessSet)(CGDirectDisplayID, float);
bool pd_change_brightness(float delta, float *new_value) {
    static void *display_handle;
    if (!new_value || !isfinite(delta)) return false;
    if (!display_handle) display_handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY | RTLD_LOCAL);
    if (!display_handle) return false;
    BrightnessGet get = (BrightnessGet)dlsym(display_handle, "DisplayServicesGetBrightness");
    BrightnessSet set = (BrightnessSet)dlsym(display_handle, "DisplayServicesSetBrightness");
    if (!get || !set) return false;
    CGDirectDisplayID ids[16];
    uint32_t count = 0;
    if (CGGetOnlineDisplayList(16, ids, &count) != kCGErrorSuccess) return false;
    for (uint32_t i = 0; i < count; i++) {
        if (!CGDisplayIsBuiltin(ids[i])) continue;
        float current;
        if (get(ids[i], &current) != 0 || !isfinite(current)) continue;
        // Keep the display usable even after a long downward swipe.
        float value = fminf(1.0f, fmaxf(0.035f, current + delta));
        if (set(ids[i], value) == 0) { *new_value = value; return true; }
    }
    return false;
}
