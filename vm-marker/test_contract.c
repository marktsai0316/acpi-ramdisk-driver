#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "patch_table.h"
#include "template_bytes.h"

static void repair(unsigned char *a,size_t n)
{
    unsigned sum=0;
    a[9]=0;
    for(size_t i=0;i<n;++i) sum+=a[i];
    a[9]=(unsigned char)(0U-sum);
}

int main(int argc,char **argv)
{
    unsigned char copy[sizeof(rm_table)];
    const unsigned char start[]={0,0x80,0x34,0x12,0,0,0,0};
    const unsigned char end[]={0xff,0x8f,0x34,0x12,0,0,0,0};
    size_t pos=0;
    unsigned sum=0;
    assert(argc==2);
    assert(RM_ALLOWED(0x12348000ULL,4096) && RM_ALLOWED(0xfffff000ULL,4096));
    assert(!RM_ALLOWED(0,4096) && !RM_ALLOWED(0x12348001ULL,4096));
    assert(!RM_ALLOWED(0x100000000ULL,4096) && !RM_ALLOWED(0x12348000ULL,8192));
    assert(!RM_ALLOWED(0x12348000ULL,0));
    memcpy(copy,rm_table,sizeof(copy));
    assert(!rm_patch(copy,sizeof(copy),0x12348001ULL));
    assert(!memcmp(copy,rm_table,sizeof(copy)));
    assert(!rm_patch(copy,sizeof(copy)-1,0x12348000ULL));
    copy[9]^=1;
    assert(!rm_patch(copy,sizeof(copy),0x12348000ULL));
    memcpy(copy,rm_table,sizeof(copy));
    for(size_t i=36;i+46<=sizeof(copy);++i)
        if(copy[i]==0x8a && copy[i+1]==0x2b && copy[i+17]==0xd5) pos=i;
    assert(pos!=0);
    copy[pos+5]^=2;
    repair(copy,sizeof(copy));
    assert(!rm_patch(copy,sizeof(copy),0x12348000ULL));
    memcpy(copy,rm_table,sizeof(copy));
    assert(rm_patch(copy,sizeof(copy),0x12348000ULL));
    assert(!memcmp(copy+pos+14,start,8) && !memcmp(copy+pos+22,end,8));
    for(size_t i=0;i<sizeof(copy);++i) sum+=copy[i];
    assert((sum&255)==0);
    assert(!rm_patch(copy,sizeof(copy),0x12349000ULL));
    FILE *out=fopen(argv[1],"wb");
    assert(out && fwrite(copy,1,sizeof(copy),out)==sizeof(copy) && fclose(out)==0);
    puts("PASS: resource bounds, malformed template rejection, SSDT range and checksum");
    return 0;
}
