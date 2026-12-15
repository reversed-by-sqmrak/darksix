#include "darkos6_schedule.h"
#include <stdio.h>
#include <stdlib.h>

static int failures;

static void expect_contains(int minute, int start, int end, bool expected, const char *what)
{
    bool got = darkos6_schedule_contains(minute, start, end);
    if (got != expected) {
        fprintf(stderr, "fail %s: minute %d in [%d,%d) gave %d\n", what, minute, start, end, got);
        failures++;
    }
}

static void expect_normalize(int minute, int expected, const char *what)
{
    int got = darkos6_schedule_normalize(minute);
    if (got != expected) {
        fprintf(stderr, "fail %s: normalize %d gave %d\n", what, minute, got);
        failures++;
    }
}

int main(void)
{
    // equal bounds cover the whole day, as the original returned true
    expect_contains(0, 420, 420, true, "equal bounds midnight");
    expect_contains(1439, 100, 100, true, "equal bounds last minute");

    // a plain day interval
    expect_contains(600, 480, 1080, true, "inside day");
    expect_contains(479, 480, 1080, false, "before day start");
    expect_contains(1080, 480, 1080, false, "day end is exclusive");
    expect_contains(1439, 480, 1080, false, "after day end");

    // the default 20:00 to 07:00 window wraps midnight
    expect_contains(1200, 1200, 420, true, "wrap at start");
    expect_contains(0, 1200, 420, true, "wrap after midnight");
    expect_contains(419, 1200, 420, true, "wrap last minute");
    expect_contains(420, 1200, 420, false, "wrap end exclusive");
    expect_contains(900, 1200, 420, false, "wrap outside");
    expect_contains(1199, 1200, 420, false, "wrap just before");

    // normalization
    expect_normalize(0, 0, "zero");
    expect_normalize(1439, 1439, "last");
    expect_normalize(1440, 0, "one day");
    expect_normalize(-1, 1439, "minus one");
    expect_normalize(-1440, 0, "minus day");
    expect_normalize(2880, 0, "two days");

    // the switch reads raw minutes, out of range values must still behave
    expect_contains(600, -60, 1080, true, "negative start normalizes");
    expect_contains(60, 1200, 1501, true, "end past midnight");

    if (failures != 0) {
        fprintf(stderr, "%d schedule checks failed\n", failures);
        return EXIT_FAILURE;
    }
    printf("schedule checks passed\n");
    return EXIT_SUCCESS;
}
