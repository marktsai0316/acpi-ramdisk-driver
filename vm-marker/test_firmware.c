/* Linux 主機的 EFI 介面替身：一般行程虛擬 RAM，絕不指向實體地址。 */
#define _GNU_SOURCE
#include <Uefi.h>
#include <Protocol/AcpiTable.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include "contract.h"

EFI_STATUS EFIAPI RmEntry(EFI_HANDLE, EFI_SYSTEM_TABLE *);
static void *page;
static int reject_install, installed, released, reject_alloc;

static EFI_STATUS EFIAPI Install(EFI_ACPI_TABLE_PROTOCOL *self, VOID *raw, UINTN n, UINTN *key)
{
    (void)self;
    unsigned char *a=raw;
    unsigned sum=0;
    assert(page && n>=36 && !memcmp(a,"SSDT",4));
    for (UINTN i=0;i<n;++i) sum+=a[i];
    assert((sum&255)==0);
#ifdef RM_TEST_BAD_MARKER
    assert(((char *)page)[0]=='X');
#else
    assert(!memcmp(page,RM_MARKER,sizeof(RM_MARKER)));
#endif
    assert(((char *)page)[RM_PAGE-1]==0);
    ++installed;
    *key=1;
    return reject_install?EFI_DEVICE_ERROR:EFI_SUCCESS;
}
static EFI_ACPI_TABLE_PROTOCOL protocol={Install,NULL};

static EFI_STATUS EFIAPI Locate(EFI_GUID *guid, VOID *reg, VOID **out)
{
    EFI_GUID expected=EFI_ACPI_TABLE_PROTOCOL_GUID;
    assert(!memcmp(guid,&expected,sizeof(expected)) && !reg);
    *out=&protocol;
    return EFI_SUCCESS;
}
static EFI_STATUS EFIAPI Allocate(EFI_ALLOCATE_TYPE type,EFI_MEMORY_TYPE memory,
                                  UINTN count,EFI_PHYSICAL_ADDRESS *address)
{
    assert(type==AllocateMaxAddress && memory==EfiACPIMemoryNVS && count==1 &&
           *address==0xffffffffULL);
    if (reject_alloc) return EFI_OUT_OF_RESOURCES;
    page=mmap(NULL,RM_PAGE,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS|MAP_32BIT,-1,0);
    assert(page!=MAP_FAILED && RM_ALLOWED((UINTN)page,RM_PAGE));
    memset(page,0xcc,RM_PAGE);
    *address=(UINTN)page;
    return EFI_SUCCESS;
}
static EFI_STATUS EFIAPI Free(EFI_PHYSICAL_ADDRESS address,UINTN n)
{
    assert(n==1 && address==(UINTN)page);
    assert(munmap(page,RM_PAGE)==0);
    page=NULL;
    ++released;
    return EFI_SUCCESS;
}
static EFI_STATUS EFIAPI Print(EFI_SIMPLE_TEXT_OUTPUT_PROTOCOL *self, CHAR16 *str)
{
    (void)self;
    assert(str && *str);
    return EFI_SUCCESS;
}

int main(void)
{
    EFI_BOOT_SERVICES bs={0};
    EFI_SIMPLE_TEXT_OUTPUT_PROTOCOL console={0};
    EFI_SYSTEM_TABLE st={0};
    bs.LocateProtocol=Locate; bs.AllocatePages=Allocate; bs.FreePages=Free;
    console.OutputString=Print; st.BootServices=&bs; st.ConOut=&console;
    reject_alloc=1;
    assert(RmEntry(NULL,&st)==EFI_OUT_OF_RESOURCES && !installed && !released);
    reject_alloc=0; reject_install=1;
    assert(RmEntry(NULL,&st)==EFI_DEVICE_ERROR && installed==1 && released==1 && !page);
    reject_install=0;
    assert(RmEntry(NULL,&st)==EFI_SUCCESS && installed==2 && released==1 && page);
    assert(munmap(page,RM_PAGE)==0);
    puts("PASS: EFI application integration against host protocol substitutes");
    return 0;
}
