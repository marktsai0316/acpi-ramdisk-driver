/* 樣板由 EFI App 寫入動態位址後才可安裝。不得以 -acpitable 注入原始 AML。 */
DefinitionBlock ("", "SSDT", 2, "RDLAB ", "RDMARK01", 1)
{
    Scope (\_SB)
    {
        Device (RDMK)
        {
            Name (_HID, "GBT5566")
            Name (_UID, Zero)
            Name (_CRS, ResourceTemplate ()
            {
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadOnly,
                    0x0,
                    0x00000000D5A67000,
                    0x00000000D5A67FFF,
                    0x0,
                    0x1000)
            })
        }
    }
}
