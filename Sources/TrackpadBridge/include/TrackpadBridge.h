#ifndef PADDIAL_TRACKPAD_BRIDGE_H
#define PADDIAL_TRACKPAD_BRIDGE_H
#include <stdint.h>
#include <stdbool.h>
/// count=0 means lift; count>1 means multiple/ambiguous contacts.
/// The callback may arrive on a background thread.
typedef void (*PDFrameCallback)(int32_t count, int32_t identifier, float x, float y);
int pd_start(PDFrameCallback callback);
void pd_stop(void);
const char *pd_last_error(void);
bool pd_change_brightness(float delta, float *new_value);
#endif
