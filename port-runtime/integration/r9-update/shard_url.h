#pragma once
#include <stdbool.h>
#include <stddef.h>
/* Only canonical signed-bundle HTTPS endpoint; ASCII DNS/IPv4 host, optional :443, no escapes,
 * userinfo, query, fragments, dot segments, or non-ASCII. Custom input must match exact endpoint. */
bool usm_shard_url(const char *manifest,const char *digest,char *dest,size_t cap);
bool usm_shard_endpoint_matches(const char *configured,const char *request);
