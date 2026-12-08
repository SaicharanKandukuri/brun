/* SPDX-License-Identifier: Apache-2.0 */

#ifndef BRUN_H
#define BRUN_H

#ifdef __cplusplus
extern "C" {
#endif

int brun_path_is_allowed(const char *path);
void *brun_open(const char *path);
void *brun_symbol(void *handle, const char *symbol);
int brun_close(void *handle);
const char *brun_error(void);

#ifdef __cplusplus
}
#endif

#endif
