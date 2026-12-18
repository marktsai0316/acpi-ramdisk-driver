#!/usr/bin/env bash
# 從已安裝的工具鏈交叉建置；不下載、不安裝、不簽章、不接觸裝置。
set -euo pipefail
cd "$(dirname "$0")"
: "${EDK2:?請指向含 MdePkg 的 EDK II 目錄}"
: "${WDK:?請指向含 Include 與 Lib 的 WDK 目錄}"
: "${LLVM_BIN:?請指向含 clang 與 lld-link 的目錄}"
: "${IASL:=iasl}"
: "${SDK_VERSION:=10.0.26100.0}"
: "${CC:=cc}"

mkdir -p build
"$IASL" -p build/template ram_marker.asl
python3 - build/template.aml build/template_bytes.h <<'PY'
import pathlib,sys
b = pathlib.Path(sys.argv[1]).read_bytes()
pathlib.Path(sys.argv[2]).write_text("static unsigned char rm_table[] = {" +
    ",".join(f"0x{x:02x}" for x in b) + "};\n")
PY
for mode in good bad; do
    opt=()
    if [[ "$mode" == bad ]]; then opt=(-DRM_TEST_BAD_MARKER); fi
    "$LLVM_BIN/clang" --target=x86_64-pc-windows-msvc -ffreestanding -fno-stack-protector \
        -fshort-wchar -Wall -Wextra -Werror -Wno-ignored-pragma-intrinsic -O2 \
        -I"$EDK2/MdePkg/Include" -I"$EDK2/MdePkg/Include/X64" -Ibuild \
        "${opt[@]}" -c firmware.c -o "build/fw-$mode.obj"
    "$LLVM_BIN/lld-link" /machine:x64 /subsystem:efi_application /entry:RmEntry \
        /nodefaultlib "/out:build/RmMarker-$mode.efi" "build/fw-$mode.obj"
done

inc="$WDK/Include"
lib="$WDK/Lib"
python3 - "$inc" "$SDK_VERSION" build/wdk-vfs.json <<'PY'
import json,sys
from pathlib import Path
root, ver, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
dirs = [root/ver/p for p in ("km","shared","km/crt")] + [root/"wdf/kmdf/1.33"]
out.write_text(json.dumps({"version":0,"case-sensitive":False,"roots":[
    {"type":"directory","name":str(d.resolve()),"contents":[
        {"type":"file","name":p.name,"external-contents":str(p.resolve())}
        for p in d.iterdir() if p.is_file()]} for d in dirs]}))
PY
"$LLVM_BIN/clang" --driver-mode=cl --target=x86_64-pc-windows-msvc /c /kernel /W3 /WX /O2 \
    /D_AMD64_ /DWINVER=0x0A00 /D_WIN32_WINNT=0x0A00 /DNTDDI_VERSION=0x0A00000B \
    /DKMDF_VERSION_MAJOR=1 /DKMDF_VERSION_MINOR=33 -Wno-nonportable-include-path \
    -Wno-unknown-pragmas -Wno-ignored-pragma-intrinsic -Xclang -ivfsoverlay \
    -Xclang build/wdk-vfs.json /imsvc"$inc/$SDK_VERSION/km" /imsvc"$inc/$SDK_VERSION/shared" \
    /imsvc"$inc/$SDK_VERSION/km/crt" /imsvc"$inc/wdf/kmdf/1.33" /Fobuild/driver.obj driver.c
"$LLVM_BIN/lld-link" /machine:x64 /subsystem:native /driver /entry:FxDriverEntry \
    /nodefaultlib /out:build/ram-marker.sys build/driver.obj \
    "$lib/wdf/kmdf/x64/1.33/wdfdriverentry.lib" "$lib/wdf/kmdf/x64/1.33/wdfldr.lib" \
    "$lib/$SDK_VERSION/km/x64/ntoskrnl.lib" "$lib/$SDK_VERSION/km/x64/bufferoverflowfastfailk.lib"
cp ram-marker.inf build/
"$CC" -Wall -Wextra -Werror -std=c11 -Ibuild test_contract.c -o build/test_contract
build/test_contract build/patched.aml

# Linux x86-64：用行程自有的虛擬 RAM 模擬 EFI protocol，非 QEMU/Windows 實測。
if [[ "$(uname -s):$(uname -m)" == Linux:x86_64 ]]; then
    for mode in good bad; do
        opt=()
        if [[ "$mode" == bad ]]; then opt=(-DRM_TEST_BAD_MARKER); fi
        "$CC" -std=c11 -Wall -Wextra -Werror -fshort-wchar -Ibuild \
            -I"$EDK2/MdePkg/Include" -I"$EDK2/MdePkg/Include/X64" \
            "${opt[@]}" firmware.c test_firmware.c -o "build/test-fw-$mode"
        "build/test-fw-$mode"
    done
fi
