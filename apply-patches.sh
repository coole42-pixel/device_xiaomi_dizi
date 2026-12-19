#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: Paranoid Android
# SPDX-License-Identifier: Apache-2.0
#
# Apply patches required to build AOSPA calcite (Android 17) for Xiaomi Redmi Pad Pro (dizi).
#
# Applied (2 platform patches + 1 vendor namespace fix):
#   1. frameworks/native: 0001-renderengine-Force-realtime-Vulkan-queue-priority-wh.patch
#      (Adreno V@0615.98 exposes VK_EXT_global_priority without _query; retries REALTIME->HIGH->MEDIUM.)
#   2. build/make:        0001-releasetools-accept-target-files-zips-in-PartitionMa.patch
#      (Common.py PartitionMapFromTargetFiles still assumes an extracted directory on calcite.)
#   3. vendor/xiaomi/dizi/Android.bp:
#      Replace nonexistent/root-namespace EvoX/Lineage soong_namespace imports with AOSPA calcite paths.
#
# Skipped (3 EvoX/Lineage patches not needed on AOSPA calcite):
#   - system/core:    0001-init-Keep-data-resource-cache-on-upgrade.patch
#                     (AOSPA init.rc does not wipe /data/resource-cache on upgrade.)
#   - vendor/gms:     0001-gms-Match-CrossDeviceAccessServicePrimary-uses-libra.patch
#                     (AOSPA ships CrossDeviceServices, not CrossDeviceAccessServicePrimary.)
#   - vendor/lineage: 0001-config-Prefix-the-kernel-out-dir-for-any-relative-OU.patch
#                     (Not applicable; AOSPA does not have vendor/lineage.)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
PATCH_ROOT="${SCRIPT_DIR}/patches"

apply_git_patch() {
    local rel_repo="$1"
    local patch_file="${PATCH_ROOT}/$2"
    local repo_dir="${TOP}/${rel_repo}"

    if [ ! -d "${repo_dir}" ]; then
        echo "ERROR: repo directory not found: ${repo_dir}" >&2
        exit 1
    fi
    if [ ! -f "${patch_file}" ]; then
        echo "ERROR: patch file not found: ${patch_file}" >&2
        exit 1
    fi

    if git -C "${repo_dir}" apply --reverse --check "${patch_file}" 2>/dev/null; then
        echo "SKIP (already applied): ${rel_repo} <- $(basename "${patch_file}")"
        return 0
    fi

    echo "APPLY: ${rel_repo} <- $(basename "${patch_file}")"
    if git -C "${repo_dir}" am --3way "${patch_file}"; then
        return 0
    fi

    echo "WARN: git am failed for ${rel_repo}, aborting am and trying git apply --check" >&2
    git -C "${repo_dir}" am --abort || true
    git -C "${repo_dir}" apply --check "${patch_file}"
    git -C "${repo_dir}" apply "${patch_file}"
}

apply_git_patch "frameworks/native" \
    "frameworks/native/0001-renderengine-Force-realtime-Vulkan-queue-priority-wh.patch"

apply_git_patch "build/make" \
    "build/make/0001-releasetools-accept-target-files-zips-in-PartitionMa.patch"

# Fix vendor/xiaomi/dizi/Android.bp soong_namespace imports and remove prebuilt HIDL libs
# that collide with system_ext-scoped hidl_interface modules in vendor/aospa/interfaces/qcom/.
# Soong hard-errors if an imported path does not exist or does not declare soong_namespace {}.
# In AOSPA calcite, hardware/qcom/display, commonsys(-intf)/display, and dataservices live
# in the root namespace, while WLAN lives at hardware/qcom/wlan/qcwcn.
VENDOR_BP="${TOP}/vendor/xiaomi/dizi/Android.bp"
if [ -f "${VENDOR_BP}" ]; then
    python3 - "${VENDOR_BP}" <<'PY'
import re, sys

bp_path = sys.argv[1]
with open(bp_path, "r", encoding="utf-8") as f:
    content = f.read()

orig = content

old_block = """soong_namespace {
    imports: [
        "hardware/qcom-caf/sm8450",
        "hardware/qcom-caf/wlan",
        "hardware/xiaomi",
        "vendor/qcom/opensource/commonsys/display",
        "vendor/qcom/opensource/commonsys-intf/display",
        "vendor/qcom/opensource/dataservices",
    ],
}"""

new_block = """soong_namespace {
    imports: [
        "hardware/qcom/wlan/qcwcn",
        "hardware/xiaomi",
    ],
}"""

if new_block in content:
    print("SKIP (already patched): vendor/xiaomi/dizi/Android.bp soong_namespace imports")
elif old_block in content:
    content = content.replace(old_block, new_block, 1)
    print("APPLY: vendor/xiaomi/dizi/Android.bp soong_namespace imports")
else:
    print("ERROR: unexpected soong_namespace block in vendor/xiaomi/dizi/Android.bp", file=sys.stderr)
    sys.exit(1)

# Remove cc_prebuilt_library_shared blocks that override system_ext hidl_interface modules
# from vendor/aospa/interfaces/qcom/ (Soong rejects vendor vs system_ext partition mismatch).
for mod in ("com.qualcomm.qti.bluetooth_audio@1.0", "vendor.qti.hardware.fm@1.0"):
    pat = re.compile(
        r'\ncc_prebuilt_library_shared \{\n    name: "' + re.escape(mod) + r'",.*?\n\}\n',
        re.S,
    )
    if pat.search(content):
        content = pat.sub("\n", content, count=1)
        print(f"APPLY: removed duplicate prebuilt {mod} from vendor/xiaomi/dizi/Android.bp")
    else:
        print(f"SKIP (already removed): {mod}")

if content != orig:
    with open(bp_path, "w", encoding="utf-8") as f:
        f.write(content)
PY
else
    echo "WARN: ${VENDOR_BP} not found, skipping namespace fix" >&2
fi

# Strip leftover Dolby C2/DMS vendor entries since hardware/dolby is omitted on calcite.
# Leaving IComponentStore/default1 declared blocks mediaserver's codec list, cameraserver's
# HEIC init, and system_server's BiometricService (66s watchdog ANR).
VENDOR_DIR="${TOP}/vendor/xiaomi/dizi"
if [ -d "${VENDOR_DIR}" ]; then
    python3 - "${VENDOR_DIR}" <<'PY'
import os, re, sys

vdir = sys.argv[1]

def patch_file(rel, transform):
    path = os.path.join(vdir, rel)
    if not os.path.isfile(path):
        print(f"WARN: missing {rel}", file=sys.stderr)
        return
    with open(path, "r", encoding="utf-8") as f:
        orig = f.read()
    new = transform(orig)
    if new != orig:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        print(f"APPLY: stripped Dolby entry from vendor/xiaomi/dizi/{rel}")
    else:
        print(f"SKIP (already patched): vendor/xiaomi/dizi/{rel}")

patch_file(
    "proprietary/vendor/etc/vintf/manifest/c2_manifest_vendor_parrot.xml",
    lambda s: re.sub(r'[ \t]*<fqname>@1\.0::IComponentStore/default1</fqname>.*\r?\n', '', s),
)
patch_file(
    "proprietary/vendor/etc/media_codecs_parrot_v0.xml",
    lambda s: re.sub(r'[ \t]*<Include href="media_codecs_dolby_audio\.xml" />\r?\n', '', s),
)
patch_file(
    "dizi-vendor.mk",
    lambda s: re.sub(
        r'^.*(?:vendor\.dolby\.hardware\.dms@2\.0-service\.rc|vendor\.dolby\.media\.c2@1\.0-service\.rc|media_codecs_dolby_audio\.xml|vendor\.dolby\.hardware\.dms\.xml).*\r?\n',
        '',
        s,
        flags=re.M,
    ),
)
PY
fi

# Expose QTI kernel_headers and AudioReach/vendor compatibility modules in the root Soong
# namespace (via device/xiaomi/dizi-kernel/Android.bp, matching AOSPA's marble-kernel pattern)
# so root-namespace HALs (display, thermal-hal, data-ipa-cfg-mgr, libvmmem, recovery-ext,
# dataservices, LineageOS agm/pal/audio-ar/audioreach-graphservices) and vendor/xiaomi/dizi can
# find them without exposing dizi's rootdir/.
KERNEL_BP="${TOP}/device/xiaomi/dizi-kernel/Android.bp"
KERNEL_BP_CONTENT='// Generated by device/xiaomi/dizi/apply-patches.sh for AOSPA calcite.
// Exposes TARGET_BOARD_KERNEL_HEADERS (device/xiaomi/dizi/kernel-headers) and
// AudioReach/vendor compatibility targets in the root Soong namespace.
kernel_headers {
    name: "qti_kernel_headers",
    vendor_available: true,
    recovery_available: true,
}

kernel_headers {
    name: "qti_display_kernel_headers",
    vendor_available: true,
    recovery_available: true,
}

kernel_headers {
    name: "audio_kernel_headers",
    vendor_available: true,
    recovery_available: true,
}

kernel_headers {
    name: "qti_audio_kernel_uapi",
    vendor_available: true,
    recovery_available: true,
}

kernel_headers {
    name: "generated_kernel_headers",
    vendor_available: true,
    recovery_available: true,
}

soong_config_module_type {
    name: "android_hardware_qtiaudio_config_default",
    module_type: "cc_defaults",
    config_namespace: "android_hardware_audio",
    bool_variables: [
        "run_64bit",
    ],
    properties: ["compile_multilib"],
}

android_hardware_qtiaudio_config_default {
    name: "android_hardware_qtiaudio_config_defaults",
    soong_config_variables: {
        run_64bit: {
            compile_multilib: "64",
        },
    },
}

install_symlink {
    name: "CneApp.libvndfwk_detect_jni.qti_vendor_symlink",
    vendor: true,
    installed_location: "app/CneApp/lib/arm64/libvndfwk_detect_jni.qti.so",
    symlink_target: "/vendor/lib64/libvndfwk_detect_jni.qti.so",
}
'
if [ -d "${TOP}/device/xiaomi/dizi-kernel" ]; then
    if [ -f "${KERNEL_BP}" ] && [ "$(cat "${KERNEL_BP}")" = "${KERNEL_BP_CONTENT%$'\n'}" ]; then
        echo "SKIP (already present): device/xiaomi/dizi-kernel/Android.bp"
    else
        printf '%s' "${KERNEL_BP_CONTENT}" > "${KERNEL_BP}"
        echo "APPLY: wrote device/xiaomi/dizi-kernel/Android.bp (root-namespace kernel_headers)"
    fi
fi

echo "Done applying AOSPA calcite patches for dizi."
