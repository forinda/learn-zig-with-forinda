#include <stdio.h>
#include "pace.h"

double pace_kmh(double metres, unsigned seconds) {
    if (seconds == 0) return 0;
    return metres / 1000.0 / (seconds / 3600.0);
}

int format_pace(char *buf, size_t len, double kmh) {
    return snprintf(buf, len, "%.1f km/h", kmh);
}
