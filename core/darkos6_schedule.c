#include "darkos6_schedule.h"

int darkos6_schedule_normalize(int minute)
{
    minute %= DARKOS6_MINUTES_PER_DAY;
    if (minute < 0)
        minute += DARKOS6_MINUTES_PER_DAY;
    return minute;
}

bool darkos6_schedule_contains(int minute_of_day, int start, int end)
{
    int from = darkos6_schedule_normalize(start);
    int to = darkos6_schedule_normalize(end);
    int now = darkos6_schedule_normalize(minute_of_day);

    if (from == to)
        return true;
    if (from < to)
        return now >= from && now < to;
    return now >= from || now < to;
}
