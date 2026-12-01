/* A rider's pace, worked out in C: the game's first C code. */
#ifndef PACE_H
#define PACE_H

#include <stddef.h>

/* Average speed in km/h for `metres` ridden in `seconds`. 0 when no time has passed. */
double pace_kmh(double metres, unsigned seconds);

/* Writes "34.2 km/h" into buf (at most len bytes, with a 0 at the end). Returns the length the whole text needs, not
   counting the 0: if that's len or more, the text was cut short. */
int format_pace(char *buf, size_t len, double kmh);

#endif
