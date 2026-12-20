#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: Paranoid Android
# SPDX-License-Identifier: Apache-2.0
#
# Apply patches required to build AOSPA calcite (Android 17) for Xiaomi Redmi Pad Pro (dizi).
#
# Applied:
#   1. frameworks/native: 0001-renderengine-Force-realtime-Vulkan-queue-priority-wh.patch
#      (Adreno V@0615.98 exposes VK_EXT_global_priority without _query; retries REALTIME->HIGH->MEDIUM.)
#   2. build/make:        0001-releasetools-accept-target-files-zips-in-PartitionMa.patch
#      (Common.py PartitionMapFromTargetFiles still assumes an extracted directory on calcite.)
#   3. vendor/xiaomi/dizi/Android.bp:
#      Replace nonexistent/root-namespace EvoX/Lineage soong_namespace imports with AOSPA calcite paths,
#      drop duplicate HIDL libs (bluetooth_audio@1.0, fm@1.0), and drop msm_irqbalance (provided by QTI perf).
#   4. vendor/xiaomi/dizi/:
#      Strip leftover Dolby C2/DMS entries, colliding perf/qspm entries (msm_irqbalance.conf, qspm.policy,
#      vendor.qti.qspmhal@1.0-service[.rc]), redundant tracefs mount in init.qti.kernel.rc, and
#      com.android.providers.telephony from telephony_packages.xml.
#   5. device/xiaomi/dizi-kernel/Android.bp:
#      Expose root-namespace QTI kernel_headers and AudioReach/vendor compatibility targets.
#   6. packages/apps/Launcher3/res/xml/device_profiles.xml:
#      Drop launcher:isScalable="true" on 6_by_5/5_by_8/desktop_6_by_5 (no minCellWidth/Height -> scale=Infinity).
#   7. vendor/aospa/overlay/ParanoidLauncherOverlay/res/values/config.xml:
#      Remove stale bool/config_header_protection_supported resource.
#   8. hardware/interfaces/bluetooth/audio/aidl/default/service.cpp:
#      Remove QTI early-return blocking AOSP IBluetoothAudioProviderFactory/default AIDL registration.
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

# Remove msm_irqbalance prebuilt binary (now provided by vendor/qcom/common/vendor/perf).
irq_pat = re.compile(
    r'\ncc_prebuilt_binary \{\n    name: "msm_irqbalance",.*?\n\}\n',
    re.S,
)
if irq_pat.search(content):
    content = irq_pat.sub("\n", content, count=1)
    print("APPLY: removed duplicate prebuilt msm_irqbalance from vendor/xiaomi/dizi/Android.bp")
else:
    print("SKIP (already removed): msm_irqbalance")

# Rename 3 soc_specific prebuilt libs that collide in Make's global module namespace with
# system_ext_specific modules in vendor/qcom/common/system/perf, keeping their .so filenames via stem.
for mod in ("vendor.qti.hardware.limits@1.0", "vendor.qti.hardware.limits@1.1", "vendor.qti.qspmhal@1.0"):
    if f'    name: "{mod}_vendor",' in content:
        print(f"SKIP (already renamed): {mod}")
    else:
        def_pat = re.compile(r'^([ \t]+)name: "' + re.escape(mod) + r'",$', re.M)
        if not def_pat.search(content):
            print(f"ERROR: module definition not found for {mod} in vendor/xiaomi/dizi/Android.bp", file=sys.stderr)
            sys.exit(1)
        content = def_pat.sub(rf'\1name: "{mod}_vendor",\n\1stem: "{mod}",', content, count=1)
        ref_pat = re.compile(r'^([ \t]+)"' + re.escape(mod) + r'",$', re.M)
        content = ref_pat.sub(rf'\1"{mod}_vendor",', content)
        print(f"APPLY: renamed {mod} -> {mod}_vendor (with stem) in vendor/xiaomi/dizi/Android.bp")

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
        r'^([ \t]+)(vendor\.qti\.(?:hardware\.limits@1\.[01]|qspmhal@1\.0))([ \t]*\\?)$',
        r'\1\2_vendor\3',
        re.sub(
            r'^(?:'
            r'.*(?:vendor\.dolby\.hardware\.dms@2\.0-service\.rc|vendor\.dolby\.media\.c2@1\.0-service\.rc|media_codecs_dolby_audio\.xml|vendor\.dolby\.hardware\.dms\.xml).*'
            r'|.*proprietary/vendor/etc/msm_irqbalance\.conf.*'
            r'|.*proprietary/vendor/etc/seccomp_policy/qspm\.policy.*'
            r'|.*proprietary/vendor/etc/init/vendor\.qti\.qspmhal@1\.0-service\.rc.*'
            r'|[ \t]+msm_irqbalance[ \t]*\\?'
            r'|[ \t]+vendor\.qti\.qspmhal@1\.0-service[ \t]*\\?'
            r')\r?\n',
            '',
            s,
            flags=re.M,
        ),
        flags=re.M,
    ),
)
patch_file(
    "proprietary/vendor/etc/telephony_packages.xml",
    lambda s: re.sub(
        r'[ \t]*<packageinfo name="com\.android\.providers\.telephony" path="/system/priv-app/TelephonyProvider" />\r?\n',
        '',
        s,
    ),
)
patch_file(
    "proprietary/vendor/etc/init/hw/init.qti.kernel.rc",
    lambda s: re.sub(
        r'^[ \t]*mount tracefs tracefs /sys/kernel/tracing\r?\n',
        '',
        s,
        flags=re.M,
    ),
)
PY
fi

# Fix H1: Launcher3 6_by_5, 5_by_8, and desktop_6_by_5 declare isScalable="true" without
# minCellWidth/minCellHeight/borderSpace, causing scale=Infinity -> INT_MAX/INT_MIN All Apps metrics.
LAUNCHER_PROFILES="${TOP}/packages/apps/Launcher3/res/xml/device_profiles.xml"
if [ -f "${LAUNCHER_PROFILES}" ]; then
    python3 - "${LAUNCHER_PROFILES}" <<'PY'
import re, sys, xml.etree.ElementTree as ET

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    orig = f.read()

def strip_scalable(m):
    return re.sub(r'[ \t]*launcher:isScalable="true"\r?\n', '', m.group(0))

new = re.sub(
    r'<grid-option\b[^>]*launcher:name="(?:6_by_5|5_by_8|desktop_6_by_5)"[^>]*>',
    strip_scalable,
    orig,
    flags=re.S,
)
if new != orig:
    ET.fromstring(new)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("APPLY: removed launcher:isScalable=\"true\" from 6_by_5/5_by_8/desktop_6_by_5 in device_profiles.xml")
else:
    print("SKIP (already patched): packages/apps/Launcher3/res/xml/device_profiles.xml")
PY
else
    echo "WARN: ${LAUNCHER_PROFILES} not found, skipping Launcher3 profile fix" >&2
fi

# Fix L7: Remove stale bool/config_header_protection_supported from ParanoidLauncherOverlay.
LAUNCHER_OVERLAY="${TOP}/vendor/aospa/overlay/ParanoidLauncherOverlay/res/values/config.xml"
if [ -f "${LAUNCHER_OVERLAY}" ]; then
    python3 - "${LAUNCHER_OVERLAY}" <<'PY'
import re, sys, xml.etree.ElementTree as ET

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    orig = f.read()

new = re.sub(
    r'(?:[ \t]*<!-- config used to determine if header protection is supported in AllApps -->\r?\n)?[ \t]*<bool name="config_header_protection_supported">true</bool>\r?\n',
    '',
    orig,
)
if new != orig:
    ET.fromstring(new)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("APPLY: removed stale config_header_protection_supported from ParanoidLauncherOverlay")
else:
    print("SKIP (already patched): vendor/aospa/overlay/ParanoidLauncherOverlay/res/values/config.xml")
PY
else
    echo "WARN: ${LAUNCHER_OVERLAY} not found, skipping ParanoidLauncherOverlay cleanup" >&2
fi

# Fix H3: Re-enable AOSP IBluetoothAudioProviderFactory/default AIDL registration by removing
# the QTI early-return workaround in hardware/interfaces/bluetooth/audio/aidl/default/service.cpp.
BT_AUDIO_SVC="${TOP}/hardware/interfaces/bluetooth/audio/aidl/default/service.cpp"
if [ -f "${BT_AUDIO_SVC}" ]; then
    python3 - "${BT_AUDIO_SVC}" <<'PY'
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    orig = f.read()

war_block = (
    '    binder_status_t aidl_status_war = STATUS_UNKNOWN_ERROR;\n'
    '    ALOGW_IF(aidl_status_war == STATUS_OK, "Could not register AOSP HAL, status=%d", aidl_status_war);\n'
    '    return aidl_status_war;\n'
)
if war_block in orig:
    new = orig.replace(war_block, '', 1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("APPLY: removed QTI early-return in bluetooth/audio/aidl/default/service.cpp")
else:
    print("SKIP (already patched): hardware/interfaces/bluetooth/audio/aidl/default/service.cpp")
PY
else
    echo "WARN: ${BT_AUDIO_SVC} not found, skipping BT audio AIDL fix" >&2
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

# Tune vendor/xiaomi/dizi post-boot ZRAM (zstd), WALT, and UFS I/O defaults.
VENDOR_DIR="${TOP}/vendor/xiaomi/dizi/proprietary/vendor"
if [ -d "${VENDOR_DIR}" ]; then
    python3 - "${VENDOR_DIR}" <<'PY'
import os, re, sys

vdir = sys.argv[1]

def patch_file(rel, transform, desc):
    path = os.path.join(vdir, rel)
    if not os.path.isfile(path):
        print(f"WARN: {path} not found, skipping {desc}", file=sys.stderr)
        return
    with open(path, "r", encoding="utf-8") as f:
        orig = f.read()
    new = transform(orig)
    if new != orig:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        print(f"APPLY: {desc} ({rel})")
    else:
        print(f"SKIP (already patched): {rel}")

def patch_qcom_post_boot(t):
    t = t.replace("echo lz4 > /sys/block/zram0/comp_algorithm", "echo zstd > /sys/block/zram0/comp_algorithm")
    # Guard vendor ZRAM setup when Android 17 mmd owns zram0 (writeback + zstd).
    # Uses ro.vendor.dizi.mmd_zram (vendor_public_prop) instead of private mmd_shared_prop.
    guard_anchor = "function configure_zram_parameters() {\n"
    guard_snippet = (
        "function configure_zram_parameters() {\n"
        "    if [ \"$(getprop ro.vendor.dizi.mmd_zram)\" == \"true\" ]; then\n"
        "        return\n"
        "    fi\n"
    )
    if 'getprop ro.vendor.dizi.mmd_zram' not in t and guard_anchor in t:
        t = t.replace(guard_anchor, guard_snippet, 1)
    return t

patch_file(
    "bin/init.qcom.post_boot.sh",
    patch_qcom_post_boot,
    "guard ZRAM setup for mmd via ro.vendor.dizi.mmd_zram and switch comp_algorithm lz4 -> zstd",
)

def patch_kernel_post_boot(t):
    t = t.replace("echo lz4 > /sys/block/zram0/comp_algorithm", "echo zstd > /sys/block/zram0/comp_algorithm")
    t = t.replace("		ra_kb=512\n", "		ra_kb=128\n")
    # Switch existing mmd.zram.enabled guard (private mmd_shared_prop, denied to vendor shell)
    # to vendor_public_prop ro.vendor.dizi.mmd_zram.
    t = t.replace('getprop mmd.zram.enabled', 'getprop ro.vendor.dizi.mmd_zram')
    guard_anchor = "function configure_zram_parameters() {\n"
    guard_snippet = (
        "function configure_zram_parameters() {\n"
        "\tif [ \"$(getprop ro.vendor.dizi.mmd_zram)\" == \"true\" ]; then\n"
        "\t\treturn\n"
        "\tfi\n"
    )
    if 'getprop ro.vendor.dizi.mmd_zram' not in t and guard_anchor in t:
        t = t.replace(guard_anchor, guard_snippet, 1)
    t = t.replace("echo 180 > /proc/sys/vm/swappiness", "echo 100 > /proc/sys/vm/swappiness")
    ra_anchor = "\t\t\techo $ra_kb > $dm\n"
    iostats_snippet = (
        "\t\t\techo $ra_kb > $dm\n"
        "\t\t\tcase \"$dm\" in\n"
        "\t\t\t\t*/dm-*)\n"
        "\t\t\t\t\tif [ -f \"$(dirname $dm)/iostats\" ]; then\n"
        "\t\t\t\t\t\techo 0 > \"$(dirname $dm)/iostats\"\n"
        "\t\t\t\t\tfi\n"
        "\t\t\t\t\t;;\n"
        "\t\t\tesac\n"
    )
    if '*/dm-*' not in t and ra_anchor in t:
        t = t.replace(ra_anchor, iostats_snippet, 1)
    return t

patch_file(
    "bin/init.kernel.post_boot.sh",
    patch_kernel_post_boot,
    "guard ZRAM setup for mmd, set swappiness 100, and cap >4GB readahead to 128 KB",
)

def patch_media_codecs_perf(t):
    # Prioritize dav1d (c2.android.av1-dav1d.decoder) over libgav1 (c2.android.av1.decoder)
    # and advertise realistic 1080p60/1440p60 performance limits for SM7435P.
    t = re.sub(
        r'<MediaCodec name="c2\.android\.av1\.decoder" type="video/av01" update="true"(?!.*enabled=)',
        '<MediaCodec name="c2.android.av1.decoder" type="video/av01" update="true" enabled="false" rank="2147483647"',
        t,
    )
    old_dav1d = (
        '        <MediaCodec name="c2.android.av1-dav1d.decoder" type="video/av01" update="true">\n'
        '            <Limit name="measured-frame-rate-352x288" range="467-1028" />\n'
        '            <Limit name="measured-frame-rate-640x360" range="371-817" />\n'
        '            <Limit name="measured-frame-rate-720x480" range="305-671" />\n'
        '            <Limit name="measured-frame-rate-1280x720" range="164-361" />\n'
        '        </MediaCodec>'
    )
    new_dav1d = (
        '        <MediaCodec name="c2.android.av1-dav1d.decoder" type="video/av01" update="true" rank="8">\n'
        '            <Limit name="measured-frame-rate-352x288" range="467-1028" />\n'
        '            <Limit name="measured-frame-rate-640x360" range="371-817" />\n'
        '            <Limit name="measured-frame-rate-720x480" range="305-671" />\n'
        '            <Limit name="measured-frame-rate-1280x720" range="164-361" />\n'
        '            <Limit name="measured-frame-rate-1920x1080" range="75-165" />\n'
        '            <Limit name="measured-frame-rate-2560x1440" range="45-95" />\n'
        '        </MediaCodec>'
    )
    if old_dav1d in t:
        t = t.replace(old_dav1d, new_dav1d, 1)
    return t

patch_file(
    "etc/media_codecs_performance_parrot_v0.xml",
    patch_media_codecs_perf,
    "prioritize dav1d AV1 decoder with 1080p/1440p rates and disable libgav1",
)

def patch_parrot_post_boot(t):
    t = t.replace(
        "echo -6 > /sys/devices/system/cpu/cpufreq/policy$goldpolicy_id/walt/boost",
        "echo 0 > /sys/devices/system/cpu/cpufreq/policy$goldpolicy_id/walt/boost",
    )
    t = t.replace(
        "echo 614400 > /sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq",
        "echo 806400 > /sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq",
    )
    return t

patch_file(
    "bin/init.kernel.post_boot-parrot.sh",
    patch_parrot_post_boot,
    "fix policy4 walt/boost (-6 -> 0) and policy0 rtg_boost_freq (614400 -> 806400)",
)

def patch_qti_kernel_rc(t):
    t = re.sub(
        r"(write /sys/block/sd[a-h]/queue/scheduler )(bfq|none)",
        r"\1adios",
        t,
    )
    t = re.sub(
        r"^[ \t]*write /sys/block/sd[a-h]/queue/iosched/slice_idle 0\r?\n",
        "",
        t,
        flags=re.M,
    )
    t = re.sub(
        r"(write /sys/block/dm-[0-2]/queue/read_ahead_kb )512",
        r"\g<1>128",
        t,
    )
    t = re.sub(
        r"^[ \t]*exec_background .*init\.qti\.write\.sh /sys/devices/virtual/cvp/cvp/boot 1\r?\n",
        "",
        t,
        flags=re.M,
    )
    return t

patch_file(
    "etc/init/hw/init.qti.kernel.rc",
    patch_qti_kernel_rc,
    "switch UFS sda..sdh scheduler bfq/none -> adios, drop slice_idle, set dm-0..2 readahead 128, drop cvp/boot hang",
)

def patch_vendor_sensors_rc(t):
    return re.sub(
        r"^[ \t]*exec_background .*init\.qti\.write\.sh /sys/kernel/boot_slpi/boot 1\r?\n",
        "",
        t,
        flags=re.M,
    )

patch_file(
    "etc/init/init.vendor.sensors.rc",
    patch_vendor_sensors_rc,
    "drop hanging boot_slpi write (dizi uses ADSP sensors via boot_adsp)",
)
PY
fi

echo "Done applying AOSPA calcite patches for dizi."
