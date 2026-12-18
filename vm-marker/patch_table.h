#ifndef RAM_MARKER_PATCH_TABLE_H
#define RAM_MARKER_PATCH_TABLE_H
#include "contract.h"

/* 僅改內嵌 SSDT。比對完整範本描述子，要求只出現一次。 */
static int rm_patch(unsigned char *a, unsigned n, unsigned long long addr)
{
    static const unsigned char target[] = {
        0x8a,0x2b,0x00, 0,0x0d,0x02, /* 記憶體、Consumer/Fixed、Cacheable/RO */
        0,0,0,0,0,0,0,0,
        0x00,0x70,0xa6,0xd5,0,0,0,0,
        0xff,0x7f,0xa6,0xd5,0,0,0,0,
        0,0,0,0,0,0,0,0,
        0,0x10,0,0,0,0,0,0
    };
    unsigned i, j, pos = 0, size, checksum = 0;
    if (!RM_ALLOWED(addr, RM_PAGE) || n < 36 + sizeof(target)) return 0;
    if (a[0]!='S'||a[1]!='S'||a[2]!='D'||a[3]!='T') return 0;
    size = (unsigned)a[4] | ((unsigned)a[5]<<8) | ((unsigned)a[6]<<16) | ((unsigned)a[7]<<24);
    if (size != n) return 0;
    for (i=0;i<n;++i) checksum += a[i];
    if (checksum & 255) return 0;
    for (i=36;i<=n-sizeof(target);++i) {
        for (j=0;j<sizeof(target) && a[i+j]==target[j];++j) {}
        if (j != sizeof(target)) continue;
        if (pos != 0) return 0;
        pos = i;
    }
    if (pos == 0) return 0;
    for (j=0;j<8;++j) {
        a[pos+14+j]=(unsigned char)(addr>>(8*j));
        a[pos+22+j]=(unsigned char)((addr+RM_PAGE-1)>>(8*j));
    }
    a[9]=0;
    for (i=0, checksum=0;i<n;++i) checksum+=a[i];
    a[9]=(unsigned char)(0U-checksum);
    return 1;
}
#endif
