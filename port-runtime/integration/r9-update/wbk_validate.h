#ifndef USM_WBK_VALIDATE_H
#define USM_WBK_VALIDATE_H
#include <stdbool.h>
#include <stdint.h>
typedef struct {uint32_t entries,resident,streamed; uint64_t bytes;} USMWbkInfo;
bool usm_wbk_validate_fd(int fd, USMWbkInfo *out);
/* Exact native metadata and immutable padding, codec-7 resident/stream payload edits only. */
bool usm_wbk_validate_replacement(int original_fd,int candidate_fd);
bool usm_wbk_gate_pair(int original_fd,int candidate_fd);
/* New raw audio banks are not yet catalog-verified; allow non-audio additions only. */
bool usm_wbk_gate_path(const char*,int,int);
#endif
