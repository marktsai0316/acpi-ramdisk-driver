#ifndef RAM_MARKER_CONTRACT_H
#define RAM_MARKER_CONTRACT_H

/* 僅支援單頁 VM 實驗；不接受任何來自應用程式的位址。 */
#define RM_MARKER "RDMARK-VM-v1!!!"
#define RM_PAGE 4096U
#define RM_ALLOWED(base, len) ((len) == RM_PAGE && (base) >= 0x100000ULL && \
    (base) <= 0xfffff000ULL && ((base) & (RM_PAGE - 1U)) == 0)

#endif
