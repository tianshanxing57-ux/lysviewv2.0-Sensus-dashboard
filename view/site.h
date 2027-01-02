/* site.h - the one site that is being registered with the unit: what online.c asks and unit.cpp answers. */
#pragma once
#include "util.h"

#define LOAD(p) __atomic_load_n(&(p), __ATOMIC_ACQUIRE)
#define STORE(p, v) __atomic_store_n(&(p), (v), __ATOMIC_RELEASE)

typedef struct {
  u32 site_asked, site_told;                           /* online.c: counts up when `site` is new; unit.cpp: the request it has answered */
  int site_ok;                                         /* whether the unit took it */
  char site[256];                                      /* the host to be reached */
} site_block;
