#include <ntddk.h>
#include <wdf.h>
#include "contract.h"

DRIVER_INITIALIZE DriverEntry;
EVT_WDF_DRIVER_DEVICE_ADD RmAdd;
EVT_WDF_DEVICE_PREPARE_HARDWARE RmPrepare;

static NTSTATUS RmResult(NTSTATUS s, PCSTR message)
{
    DbgPrintEx(DPFLTR_IHVDRIVER_ID,DPFLTR_ERROR_LEVEL,"RDMARK: %s (0x%08lX)\n",
               message,(ULONG)s);
    return s;
}

NTSTATUS RmPrepare(WDFDEVICE device,WDFCMRESLIST raw,WDFCMRESLIST translated)
{
    PCM_PARTIAL_RESOURCE_DESCRIPTOR a,b;
    ULONGLONG address;
    volatile const UCHAR *view;
    static const UCHAR expected[]=RM_MARKER;
    ULONG i;
    NTSTATUS status=STATUS_SUCCESS;
    UNREFERENCED_PARAMETER(device);

    /* 唯一輸入為 Windows PnP 資源；不提供裝置介面、queue 或 IOCTL。 */
    if (WdfCmResourceListGetCount(raw)!=1 || WdfCmResourceListGetCount(translated)!=1)
        return RmResult(STATUS_DEVICE_CONFIGURATION_ERROR,"reject resource count");
    a=WdfCmResourceListGetDescriptor(raw,0);
    b=WdfCmResourceListGetDescriptor(translated,0);
    if (!a || !b || a->Type!=CmResourceTypeMemory || b->Type!=CmResourceTypeMemory)
        return RmResult(STATUS_DEVICE_CONFIGURATION_ERROR,"reject resource type");
    address=(ULONGLONG)b->u.Memory.Start.QuadPart;
    if (!RM_ALLOWED(address,b->u.Memory.Length) ||
        a->u.Memory.Start.QuadPart!=b->u.Memory.Start.QuadPart ||
        a->u.Memory.Length!=b->u.Memory.Length)
        return RmResult(STATUS_DEVICE_CONFIGURATION_ERROR,"reject resource range");

    /* 唯讀映射；不讀整頁，不公開位址或內容，任何結果均立即解除映射。 */
    view=(volatile const UCHAR *)MmMapIoSpaceEx(b->u.Memory.Start,RM_PAGE,PAGE_READONLY);
    if (!view) return RmResult(STATUS_INSUFFICIENT_RESOURCES,"map failed");
    for (i=0;i<sizeof(expected);++i) {
        if (view[i]!=expected[i]) {
            status=STATUS_DATA_ERROR;
            break;
        }
    }
    MmUnmapIoSpace((PVOID)view,RM_PAGE);
    return RmResult(status,NT_SUCCESS(status)?"PASS marker matched":"reject marker mismatch");
}

NTSTATUS RmAdd(WDFDRIVER driver,PWDFDEVICE_INIT init)
{
    WDF_PNPPOWER_EVENT_CALLBACKS callbacks;
    WDFDEVICE device;
    UNREFERENCED_PARAMETER(driver);
    WDF_PNPPOWER_EVENT_CALLBACKS_INIT(&callbacks);
    callbacks.EvtDevicePrepareHardware=RmPrepare;
    WdfDeviceInitSetPnpPowerEventCallbacks(init,&callbacks);
    return WdfDeviceCreate(&init,WDF_NO_OBJECT_ATTRIBUTES,&device);
}

NTSTATUS DriverEntry(PDRIVER_OBJECT driver,PUNICODE_STRING path)
{
    WDF_DRIVER_CONFIG config;
    WDF_DRIVER_CONFIG_INIT(&config,RmAdd);
    return WdfDriverCreate(driver,path,WDF_NO_OBJECT_ATTRIBUTES,&config,WDF_NO_HANDLE);
}
