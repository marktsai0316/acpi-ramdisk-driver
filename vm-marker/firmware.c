#include <Uefi.h>
#include <Protocol/AcpiTable.h>
#include "patch_table.h"
#include "template_bytes.h"

/* 本 EFI App 僅供受控 VM；動態分配，無任何外部位址參數。 */
EFI_STATUS EFIAPI RmEntry(EFI_HANDLE ImageHandle, EFI_SYSTEM_TABLE *St)
{
    EFI_GUID guid=EFI_ACPI_TABLE_PROTOCOL_GUID;
    EFI_ACPI_TABLE_PROTOCOL *acpi=NULL;
    EFI_PHYSICAL_ADDRESS address=0xffffffffULL;
    EFI_STATUS status;
    UINTN key=0, i;
    unsigned char table[sizeof(rm_table)];
    volatile UINT8 *page;
    static const CHAR8 marker[]=RM_MARKER;
    (VOID)ImageHandle;

    status=St->BootServices->LocateProtocol(&guid,NULL,(VOID **)&acpi);
    if (EFI_ERROR(status)) return status;
    status=St->BootServices->AllocatePages(AllocateMaxAddress,EfiACPIMemoryNVS,1,&address);
    if (EFI_ERROR(status)) return status;
    for (i=0;i<sizeof(table);++i) table[i]=rm_table[i];
    if (!rm_patch(table,sizeof(table),address)) {
        status=EFI_COMPROMISED_DATA;
        goto failed;
    }
    page=(volatile UINT8 *)(UINTN)address;
    for (i=0;i<RM_PAGE;++i) page[i]=0;
    for (i=0;i<sizeof(marker);++i) page[i]=(UINT8)marker[i];
#ifdef RM_TEST_BAD_MARKER
    page[0]='X';
#endif
    status=acpi->InstallAcpiTable(acpi,table,sizeof(table),&key);
    if (EFI_ERROR(status)) goto failed;
    St->ConOut->OutputString(St->ConOut,L"RDMARK: NVS page and SSDT installed\r\n");
    return EFI_SUCCESS; /* 成功後頁面所有權留在韌體/OS 交接區，不釋放。 */
failed:
    St->BootServices->FreePages(address,1);
    St->ConOut->OutputString(St->ConOut,L"RDMARK: setup failed\r\n");
    return status;
}
