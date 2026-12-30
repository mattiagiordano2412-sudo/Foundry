#include "shard_manifest.h"
#include <string.h>
#define HDR 56u
#define BLOB 36u
#define ASSET 88u
#define ASSET2 92u
static uint32_t rd(const uint8_t*p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static uint64_t rd64(const uint8_t*p){return rd(p)|((uint64_t)rd(p+4)<<32);}
bool usm_release_blob(const USMReleaseManifest*m,uint32_t index,USMReleaseBlob*out){
 if(!m||!out||index>=m->blob_count||!m->blob_table)return false;
 const uint8_t*p=m->blob_table+BLOB*index;*out=(USMReleaseBlob){p,rd(p+32)};return true;
}
bool usm_release_next_asset(const USMReleaseManifest*m,const uint8_t**cursor,USMReleaseAsset*out){
 if(!m||!cursor||!out||!m->asset_table||!m->end)return false;
 const uint8_t*p=*cursor?*cursor:m->asset_table;
 uint32_t head=m->schema==2?ASSET2:ASSET;
 if(p<m->asset_table||p>m->end||(size_t)(m->end-p)<head)return false;
 uint32_t n=rd(p+84);if(!n||n>512u||4ull*n>(size_t)(m->end-p-head))return false;
 *out=(USMReleaseAsset){.id=rd(p),.kind=m->schema==2?rd(p+88):USM_RELEASE_REPLACE,.base_size=rd64(p+4),.output_size=rd64(p+12),.base_sha256=p+20,.output_sha256=p+52,.ordered_refs=p+head,.part_count=n};
 *cursor=p+head+4u*n;return true;
}
bool usm_release_part(const USMReleaseAsset*a,uint32_t i,uint32_t*out){if(!a||!out||i>=a->part_count||!a->ordered_refs)return false;*out=rd(a->ordered_refs+4*i);return true;}
bool usm_release_parse(const uint8_t*p,size_t n,uint32_t min,const uint8_t build_pin[32],USMReleaseVerify verify,void*key,USMReleaseAllowedAsset allowed,void*allowed_ctx,USMReleaseManifest*out){
 if(out)memset(out,0,sizeof *out);
 if(!out||!p||!build_pin||!verify||!allowed||n<HDR+USM_RELEASE_SIGNATURE||n>USM_RELEASE_MAX_MANIFEST)return false;
 size_t body=n-USM_RELEASE_SIGNATURE;if(!verify(p,body,p+body,USM_RELEASE_SIGNATURE,key))return false;
 uint32_t schema=!memcmp(p,"USMREL01",8)?1:!memcmp(p,"USMREL02",8)?2:0;
 if(!schema||rd(p+8)!=USM_RELEASE_ABI||rd(p+12)<=min||memcmp(p+16,build_pin,32))return false;
 uint32_t nb=rd(p+48),na=rd(p+52);if(!nb||nb>USM_RELEASE_MAX_BLOBS||!na||na>USM_RELEASE_MAX_ASSETS||BLOB*nb>body-HDR)return false;
 USMReleaseManifest v={.version=rd(p+12),.schema=schema,.blob_count=nb,.asset_count=na,.build=p+16,.blob_table=p+HDR,.asset_table=p+HDR+BLOB*nb,.end=p+body};
 for(uint32_t i=0;i<nb;i++){USMReleaseBlob b;usm_release_blob(&v,i,&b);if(!b.size||b.size>USM_RELEASE_MAX_SHARD||(i&&memcmp(b.sha256-BLOB,b.sha256,32)>=0))return false;v.total_shards+=b.size;if(v.total_shards>USM_RELEASE_MAX_TOTAL)return false;}
 uint8_t used[USM_RELEASE_MAX_BLOBS/8]={0};uint32_t last=0,refs=0;const uint8_t*cursor=NULL;
 for(uint32_t i=0;i<na;i++){USMReleaseAsset a;if(!usm_release_next_asset(&v,&cursor,&a)||a.id<=last||!allowed(a.id,allowed_ctx)||a.base_size>USM_RELEASE_MAX_ASSET||!a.output_size||a.output_size>USM_RELEASE_MAX_ASSET)return false;
  static const uint8_t zero[32]={0};
  if(a.kind==USM_RELEASE_REPLACE){if(usm_release_reserved(a.id)||!a.base_size||!memcmp(a.base_sha256,zero,32))return false;}
  else if(a.kind==USM_RELEASE_ADD){if(schema!=2||!usm_release_reserved(a.id)||a.base_size||memcmp(a.base_sha256,zero,32))return false;}
  else return false;
  last=a.id;refs+=a.part_count;v.total_output+=a.output_size;if(refs>USM_RELEASE_MAX_REFS||v.total_output>USM_RELEASE_MAX_TOTAL)return false;
  uint64_t sum=0;for(uint32_t j=0;j<a.part_count;j++){uint32_t idx;USMReleaseBlob b;if(!usm_release_part(&a,j,&idx)||!usm_release_blob(&v,idx,&b))return false;sum+=b.size;used[idx/8]|=1u<<(idx%8);}if(sum!=a.output_size)return false;
 }
 if(cursor!=v.end)return false;
 for(uint32_t i=0;i<nb;i++)if(!(used[i/8]&(1u<<(i%8))))return false;
 *out=v;return true;
}
