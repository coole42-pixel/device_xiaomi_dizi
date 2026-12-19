#
# Copyright (C) 2024 The LineageOS Project
# SPDX-FileCopyrightText: Paranoid Android
#
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/xiaomi/dizi

BUILD_BROKEN_DUP_RULES := true

# A/B
AB_OTA_PARTITIONS := \
    boot \
    dtbo \
    odm \
    product \
    recovery \
    system \
    system_ext \
    vbmeta \
    vbmeta_system \
    vendor \
    vendor_boot \
    vendor_dlkm

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a-branchprot
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := kryo300

# Audio
AUDIO_FEATURE_ENABLED_DLKM := true
AUDIO_FEATURE_ENABLED_DTS_EAGLE := false
AUDIO_FEATURE_ENABLED_GEF_SUPPORT := true
AUDIO_FEATURE_ENABLED_HW_ACCELERATED_EFFECTS := false
AUDIO_FEATURE_ENABLED_INSTANCE_ID := true
AUDIO_FEATURE_ENABLED_PAL_HIDL := true
AUDIO_FEATURE_ENABLED_PROXY_DEVICE := true

TARGET_USES_QCOM_MM_AUDIO := false
TARGET_PROVIDES_AUDIO_HAL := true

# Bootloader
TARGET_BOOTLOADER_BOARD_NAME := parrot
TARGET_NO_BOOTLOADER := true

# Display
TARGET_SCREEN_DENSITY := 320

# Hardware
BOARD_USES_QCOM_HARDWARE := true

# HIDL / VINTF
# Note: hardware/qcom-caf/common matrices are replaced by device/qcom/common/common.mk.
# Keep device_framework_matrix.xml because vendor/xiaomi/dizi's c2_manifest_vendor_parrot.xml
# still declares android.hardware.media.c2@1.0::IComponentStore/default1.
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += \
    $(DEVICE_PATH)/configs/hidl/device_framework_matrix.xml \
    hardware/xiaomi/vintf/xiaomi_framework_compatibility_matrix.xml

DEVICE_MANIFEST_FILE += \
    $(DEVICE_PATH)/configs/hidl/manifest.xml \
    vendor/qcom/opensource/audio-hal/primary-hal/configs/common/manifest_non_qmaa.xml \
    vendor/qcom/opensource/audio-hal/primary-hal/configs/common/manifest_non_qmaa_extn.xml

# Kernel (prebuilt stock GKI and vendor modules from OS3.0.303.0.WNSEUXM)
KERNEL_PATH := $(DEVICE_PATH)-kernel

BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_RAMDISK_USE_LZ4 := true

# Exported SM7435 (parrot) 5.10 UAPI headers (supplemented with missing QTI techpack headers)
TARGET_BOARD_KERNEL_HEADERS := $(DEVICE_PATH)/kernel-headers
TARGET_HAS_GENERIC_KERNEL_HEADERS := true

# The source-built GKI Image (dizi-kernel README) is the default since b39; it boots the same
# stock dtb, dtbo and modules. DIZI_SOURCE_KERNEL=false selects the stock Image.
DIZI_SOURCE_KERNEL ?= true
ifeq ($(DIZI_SOURCE_KERNEL),true)
TARGET_PREBUILT_KERNEL := $(KERNEL_PATH)/Image-source
else
TARGET_PREBUILT_KERNEL := $(KERNEL_PATH)/Image
endif
BOARD_PREBUILT_DTBIMAGE_DIR := $(KERNEL_PATH)/dtb
BOARD_PREBUILT_DTBOIMAGE := $(KERNEL_PATH)/dtbo.img
BOARD_INCLUDE_DTB_IN_BOOTIMG := true

BOARD_BOOT_HEADER_VERSION := 4
BOARD_MKBOOTIMG_ARGS := --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_USES_GENERIC_KERNEL_IMAGE := true

BOARD_KERNEL_CMDLINE := \
    video=vfb:640x400,bpp=32,memsize=3072000 \
    disable_dma32=on \
    sysctl.kernel.firmware_config.force_sysfs_fallback=1 \
    bootinfo.fingerprint=$(AOSPA_VERSION) \
    mtdoops.fingerprint=$(AOSPA_VERSION) \
    swinfo.fingerprint=$(AOSPA_VERSION) \
    androidboot.init_fatal_reboot_target=recovery

BOARD_BOOTCONFIG := \
    androidboot.hardware=qcom \
    androidboot.memcg=1 \
    androidboot.usbcontroller=a600000.dwc3

# SELinux is enforcing. For debugging, build with DIZI_SELINUX_PERMISSIVE=true
# (ignored on user builds).
ifeq ($(DIZI_SELINUX_PERMISSIVE)-$(filter user,$(TARGET_BUILD_VARIANT)),true-)
BOARD_BOOTCONFIG += androidboot.selinux=permissive
endif

# Kernel modules
BOARD_VENDOR_RAMDISK_KERNEL_MODULES := $(wildcard $(KERNEL_PATH)/modules/vendor_ramdisk/*.ko)
BOARD_VENDOR_RAMDISK_KERNEL_MODULES_LOAD := $(strip $(shell cat $(KERNEL_PATH)/modules/vendor_ramdisk/modules.load))
BOARD_VENDOR_RAMDISK_RECOVERY_KERNEL_MODULES_LOAD := $(strip $(shell cat $(KERNEL_PATH)/modules/vendor_ramdisk/modules.load.recovery))
BOARD_VENDOR_RAMDISK_KERNEL_MODULES_BLOCKLIST_FILE := $(KERNEL_PATH)/modules/vendor_ramdisk/modules.blocklist
DIZI_EXCLUDED_DLKM_MODULES := \
    millet_binder.ko \
    millet_core.ko \
    millet_hs.ko \
    millet_oem_cgroup.ko \
    millet_pkg.ko \
    millet_sig.ko
BOARD_VENDOR_KERNEL_MODULES := $(filter-out $(addprefix %/,$(DIZI_EXCLUDED_DLKM_MODULES)),$(wildcard $(KERNEL_PATH)/modules/vendor_dlkm/*.ko))
BOARD_VENDOR_KERNEL_MODULES_LOAD := $(filter-out $(DIZI_EXCLUDED_DLKM_MODULES),$(strip $(shell cat $(KERNEL_PATH)/modules/vendor_dlkm/modules.load)))
BOARD_VENDOR_KERNEL_MODULES_BLOCKLIST_FILE := $(KERNEL_PATH)/modules/vendor_dlkm/modules.blocklist

# Source-built display driver (dizi-kernel modules-source/) instead of the stock msm_drm.ko,
# in both lists. splashfix (default since b39) reprograms the timing the bootloader leaves at
# 60 Hz (patches/0002). DIZI_SOURCE_DISPLAY=baseline for the plain source build, empty for stock.
DIZI_SOURCE_DISPLAY ?= splashfix
ifneq ($(DIZI_SOURCE_DISPLAY),)
DIZI_MSM_DRM := $(KERNEL_PATH)/modules-source/$(DIZI_SOURCE_DISPLAY)/msm_drm.ko
BOARD_VENDOR_RAMDISK_KERNEL_MODULES := $(filter-out %/msm_drm.ko,$(BOARD_VENDOR_RAMDISK_KERNEL_MODULES)) $(DIZI_MSM_DRM)
BOARD_VENDOR_KERNEL_MODULES := $(filter-out %/msm_drm.ko,$(BOARD_VENDOR_KERNEL_MODULES)) $(DIZI_MSM_DRM)
endif

# Partitions
BOARD_BOOTIMAGE_PARTITION_SIZE := 134217728
BOARD_DTBOIMG_PARTITION_SIZE := 25165824
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 104857600
BOARD_SUPER_PARTITION_SIZE := 9126805504
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 100663296

BOARD_FLASH_BLOCK_SIZE := 131072 # (BOARD_KERNEL_PAGESIZE * 64)

BOARD_USES_METADATA_PARTITION := true

BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := product system system_ext odm vendor vendor_dlkm
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 9122611200 # (BOARD_SUPER_PARTITION_SIZE - 4 MiB)
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions

BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs

TARGET_COPY_OUT_ODM := odm
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM := system
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm

# Platform
TARGET_BOARD_PLATFORM := parrot

# Power (AOSPA PowerFeature extension for NT36532 DT2W)
TARGET_POWER_FEATURE_EXT_LIB := //$(DEVICE_PATH)/power:libpowerfeature_ext_dizi

# Recovery
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/rootdir/etc/fstab.qcom
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_USERIMAGES_USE_F2FS := true

SOONG_CONFIG_NAMESPACES += ufsbsg
SOONG_CONFIG_ufsbsg += ufsframework
SOONG_CONFIG_ufsbsg_ufsframework := bsg

# Prebuilt netmgrd/adpl/qti/libnetmgr_rmnet_ext require legacy rmnetctl symbols (-DUSE_OLD_RMNET_DATA)
SOONG_CONFIG_NAMESPACES += rmnetctl
SOONG_CONFIG_rmnetctl += old_rmnet_data
SOONG_CONFIG_rmnetctl_old_rmnet_data := true

# Sepolicy
# Exclude BoardConfigQcom.mk's double inclusion because device/qcom/common/sepolicy/*/parrot
# contains an older duplicate copy of device/qcom/sepolicy_vndr/*/parrot (9 duplicate types).
# Include sepolicy_vndr (the superset) plus only the non-parrot common dirs from common/sepolicy.
TARGET_EXCLUDE_QCOM_SEPOLICY := true
include device/qcom/sepolicy_vndr/SEPolicy.mk
include vendor/aospa/sepolicy/libion/sepolicy.mk

BOARD_VENDOR_SEPOLICY_DIRS += \
    device/qcom/common/sepolicy/generic/vendor/common \
    device/qcom/common/sepolicy/qva/vendor/common \
    $(DEVICE_PATH)/sepolicy/vendor

SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
    device/qcom/common/sepolicy/common/private \
    device/qcom/common/sepolicy/generic/private \
    $(DEVICE_PATH)/sepolicy/private

SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/public

ifneq (,$(filter userdebug eng, $(TARGET_BUILD_VARIANT)))
    SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += device/qcom/common/sepolicy/qva/vendor/test
endif

ifneq ($(AOSPA_BUILD),)
    SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
        device/qcom/common/sepolicy/aospa/private \
        device/qcom/common/sepolicy/pixel/private
endif

# SurfaceFlinger
TARGET_USE_AOSP_SURFACEFLINGER := true

# HWUI renders apps with Vulkan (ro.hwui.use_vulkan, set in vendor build.prop from this).
# Recents->app launcher janky 4.6-5.7% -> 3.9% on Android 17; app sweep clean.
TARGET_USES_VULKAN := true

# System properties
TARGET_ODM_PROP += $(DEVICE_PATH)/props/odm.prop
TARGET_PRODUCT_PROP += $(DEVICE_PATH)/props/product.prop
TARGET_SYSTEM_PROP += $(DEVICE_PATH)/props/system.prop
TARGET_SYSTEM_EXT_PROP += $(DEVICE_PATH)/props/system_ext.prop
TARGET_VENDOR_PROP += $(DEVICE_PATH)/props/vendor.prop

# Vendor security patch
VENDOR_SECURITY_PATCH := $(PLATFORM_SECURITY_PATCH)

# Verified Boot
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3
BOARD_MOVE_GSI_AVB_KEYS_TO_VENDOR_BOOT := true

BOARD_AVB_RECOVERY_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA4096
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 1

BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA4096
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 2

# WiFi (WCN6750 / qca6750)
BOARD_WLAN_DEVICE := qcwcn
BOARD_HOSTAPD_DRIVER := NL80211
BOARD_HOSTAPD_PRIVATE_LIB := //hardware/qcom/wlan/qcwcn/wpa_supplicant_8_lib:lib_driver_cmd_$(BOARD_WLAN_DEVICE)
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := //hardware/qcom/wlan/qcwcn/wpa_supplicant_8_lib:lib_driver_cmd_$(BOARD_WLAN_DEVICE)
# (1 STA + 1 AP) or (1 STA + 1 of (P2P or NAN)) or (2 AP) or (2 STA)
WIFI_HAL_INTERFACE_COMBINATIONS := {{{STA}, 1}, {{AP}, 1}}, {{{STA}, 1}, {{P2P, NAN}, 1}}, {{{AP}, 2}}, {{{STA}, 2}}
WIFI_DRIVER_DEFAULT := qca_cld3
WIFI_DRIVER_STATE_CTRL_PARAM := "/dev/wlan"
WIFI_DRIVER_STATE_OFF := "OFF"
WIFI_DRIVER_STATE_ON := "ON"
WIFI_FEATURE_HOSTAPD_11AX := true
WIFI_HIDL_FEATURE_AWARE := true
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true
WPA_SUPPLICANT_VERSION := VER_0_8_X

# Vendor (ruan sets DIZI_VENDOR := ruan for its own blobs)
DIZI_VENDOR ?= dizi
include vendor/xiaomi/$(DIZI_VENDOR)/BoardConfigVendor.mk
