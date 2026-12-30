#include <unistd.h>
#include <fcntl.h>
#include "external_catalog.h"
#include "content_overlay.h"
int usm_resource_open(const char*p,int flags){int fd=usm_external_open(p,flags);return fd==-2?usm_content_open(p,flags):fd;}
int usm_resource_probe(const char*p,int flags){int fd=usm_external_probe(p,flags);return fd==-2?usm_content_probe(p,flags):fd;}

bool usm_resource_claimed(const char*p){if(usm_content_claimed(p))return true;int f=usm_external_probe(p,O_RDONLY);if(f>=0)close(f);return f!=-2;}
