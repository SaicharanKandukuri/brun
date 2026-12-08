/* SPDX-License-Identifier: Apache-2.0 */

#include "brun.h"

#include <stdio.h>

static void usage(const char *program)
{
    fprintf(stderr, "Usage: %s /vendor/or/odm/library.so [symbol]\n", program);
}

int main(int argc, char **argv)
{
    void *handle;

    if (argc < 2 || argc > 3) {
        usage(argv[0]);
        return 2;
    }
    handle = brun_open(argv[1]);
    if (handle == NULL) {
        fprintf(stderr, "brun-probe: load failed: %s\n", brun_error());
        return 1;
    }
    printf("loaded %s at %p\n", argv[1], handle);
    if (argc == 3) {
        void *symbol = brun_symbol(handle, argv[2]);
        if (symbol == NULL) {
            fprintf(stderr, "brun-probe: symbol failed: %s\n", brun_error());
            brun_close(handle);
            return 1;
        }
        printf("resolved %s at %p\n", argv[2], symbol);
    }
    return brun_close(handle) == 0 ? 0 : 1;
}
