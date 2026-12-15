/* schedule interval math, kept portable for the host tests */

#ifndef DARKOS6_SCHEDULE_H
#define DARKOS6_SCHEDULE_H

#include <stdbool.h>

#define DARKOS6_MINUTES_PER_DAY 1440

/* wraps any minute value into [0, 1440) */
int darkos6_schedule_normalize(int minute);

/* equal bounds cover the whole day; otherwise the interval wraps at midnight */
bool darkos6_schedule_contains(int minute_of_day, int start, int end);

#endif
