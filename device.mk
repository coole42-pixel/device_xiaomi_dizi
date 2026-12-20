#
# Copyright (C) 2024 The LineageOS Project
# SPDX-FileCopyrightText: Paranoid Android
#
# SPDX-License-Identifier: Apache-2.0
#

# Platform (must be set before aospa-target.mk -> device/qcom/common/common.mk)
TARGET_BOARD_PLATFORM := parrot
# dizi uses monolithic Linux 6.6.57 kernel from device/xiaomi/dizi-kernel-6.6-lkml-turbo
TARGET_USES_KERNEL_PLATFORM := false
PRODUCT_COPY_FILES += $(LOCAL_PATH)-kernel-6.6-lkml-turbo/Image:kernel
# Linux 6.6 is newer than the API 31 shipping kernel FCM entries (5.10, 5.15, 6.1).
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# Selective QTI common components:
# -av, bt, perf, usb are safe and avoid overlapping blobs in vendor/xiaomi/dizi.
# -wlan is intentionally excluded so device/qcom/wlan/parrot/wlan.mk does not pull
#  adrastea/qca6490 modules or collide on cnss-daemon (dizi uses WCN6750 / qca6750).
# -telephony is excluded (Wi-Fi-only tablet).
# -display, media, adreno, alarm, gps, init, keymaster, dsprpcd, qseecomd
#  overlap with vendor/xiaomi/dizi's OS3.0.303.0 blobs and are handled explicitly below.
TARGET_COMMON_QTI_COMPONENTS := \
    av \
    bt \
    perf \
    usb

# Linux 6.6 QTI Perf HAL overrides (placed before aospa-target.mk -> qti-perf.mk so first copy wins)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/perf/perfboostsconfig.xml:$(TARGET_COPY_OUT_VENDOR)/etc/perf/perfboostsconfig.xml \
    $(LOCAL_PATH)/configs/perf/perfconfigstore.xml:$(TARGET_COPY_OUT_VENDOR)/etc/perf/perfconfigstore.xml \
    $(LOCAL_PATH)/configs/perf/targetresourceconfigs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/perf/targetresourceconfigs.xml \
    $(LOCAL_PATH)/configs/perf/targetsysnodesconfigs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/perf/targetsysnodesconfigs.xml

# Enable virtual A/B OTA
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)

# Enable project quotas and casefolding for emulated storage without sdcardfs
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

# Setup dalvik vm configs
PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := normal large xlarge
PRODUCT_AAPT_PREF_CONFIG := xhdpi

$(call inherit-product, frameworks/native/build/tablet-10in-xhdpi-2048-dalvik-heap.mk)

# Enable USAP pool for faster cold app launches (overrides runtime_libart.mk ?=false)
PRODUCT_SYSTEM_PROPERTIES += \
    dalvik.vm.usap_pool_enabled=true

# A/B
AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_system=true \
    POSTINSTALL_PATH_system=system/bin/otapreopt_script \
    FILESYSTEM_TYPE_system=erofs \
    POSTINSTALL_OPTIONAL_system=true

AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_vendor=true \
    POSTINSTALL_PATH_vendor=bin/checkpoint_gc \
    FILESYSTEM_TYPE_vendor=erofs \
    POSTINSTALL_OPTIONAL_vendor=true

PRODUCT_PACKAGES += \
    checkpoint_gc \
    otapreopt_script

# API
BOARD_SHIPPING_API_LEVEL := 31
PRODUCT_SHIPPING_API_LEVEL := $(BOARD_SHIPPING_API_LEVEL)

# Audio
$(call soong_config_set_bool,android_hardware_audio,run_64bit,true)
$(call soong_config_set_bool,android_hardware_audio,skip_speaker_layout_channel_mask_field,true)
$(call soong_config_set,tinycompress,enable_extended_compress_format,true)

AUDIO_HAL_DIR := vendor/qcom/opensource/audio-hal/primary-hal

PRODUCT_PACKAGES += \
    android.hardware.audio@7.0-impl \
    android.hardware.audio.effect@7.0-impl \
    android.hardware.audio.service

PRODUCT_PACKAGES += \
    android.hardware.soundtrigger@2.3-impl

PRODUCT_PACKAGES += \
    audioadsprpcd \
    audio.r_submix.default \
    audio.usb.default

PRODUCT_PACKAGES += \
    lib_bt_aptx \
    lib_bt_ble \
    lib_bt_bundle \
    libagm_compress_plugin \
    libagm_mixer_plugin \
    libagm_pcm_plugin \
    libagmclient \
    libbatterylistener \
    libfmpal \
    libqcompostprocbundle \
    libqcomvisualizer \
    libqcomvoiceprocessing \
    libsndcardparser \
    libvolumelistener

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.audio.low_latency.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.low_latency.xml \
    frameworks/native/data/etc/android.hardware.audio.pro.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.pro.xml \
    frameworks/native/data/etc/android.software.midi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.midi.xml

# Place dizi's parrot audio XMLs BEFORE audio_vendor_product.mk so first copy wins.
PRODUCT_COPY_FILES += \
    $(AUDIO_HAL_DIR)/configs/parrot/microphone_characteristics.xml:$(TARGET_COPY_OUT_VENDOR)/etc/microphone_characteristics.xml \
    $(LOCAL_PATH)/configs/audio/backend_conf.xml:$(TARGET_COPY_OUT_VENDOR)/etc/backend_conf.xml \
    $(LOCAL_PATH)/configs/audio/card-defs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/card-defs.xml \
    $(LOCAL_PATH)/configs/audio/kvh2xml.xml:$(TARGET_COPY_OUT_VENDOR)/etc/kvh2xml.xml \
    $(LOCAL_PATH)/configs/audio/usecaseKvManager.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usecaseKvManager.xml

PRODUCT_COPY_FILES += \
    $(AUDIO_HAL_DIR)/configs/parrot/audio_effects.conf:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot/audio_effects.conf \
    $(LOCAL_PATH)/configs/audio/audio_effects.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot/audio_effects.xml \
    $(LOCAL_PATH)/configs/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot/audio_policy_configuration.xml \
    $(LOCAL_PATH)/configs/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot_qssi/audio_policy_configuration.xml \
    $(LOCAL_PATH)/configs/audio/resourcemanager_upd.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot/resourcemanager_upd.xml \
    $(foreach f,mixer_paths resourcemanager,$(foreach v,qrd qrd_sku1 idp idp_sku1, \
        $(LOCAL_PATH)/configs/audio/$(f)_parrot_$(v).xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio/sku_parrot/$(f)_parrot_$(v).xml))

PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usb_audio_policy_configuration.xml

# Media (c2audio seccomp policies; arm64 patched with sched_{get,set}affinity + uname for Android 17)
PRODUCT_COPY_FILES += \
    $(AUDIO_HAL_DIR)/configs/common/codec2/service/1.0/c2audio.vendor.base-arm.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/c2audio.vendor.base-arm.policy \
    $(LOCAL_PATH)/configs/seccomp/c2audio.vendor.base-arm64.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/c2audio.vendor.base-arm64.policy \
    $(AUDIO_HAL_DIR)/configs/common/codec2/service/1.0/c2audio.vendor.ext-arm.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/c2audio.vendor.ext-arm.policy \
    $(LOCAL_PATH)/configs/seccomp/c2audio.vendor.ext-arm64.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/c2audio.vendor.ext-arm64.policy

# Freeform window management (required by Android 17 SystemUI Desktop/Desks on tablets)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml

# CLO telephony helper jars required by AOSPA Settings (omitted from aospa-target.mk when TARGET_NO_TELEPHONY=true)
PRODUCT_PACKAGES += \
    telephony-ext \
    qti-telephony-hidl-wrapper \
    qti-telephony-hidl-wrapper-prd \
    qti_telephony_hidl_wrapper.xml \
    qti_telephony_hidl_wrapper_prd.xml \
    qti-telephony-utils \
    qti-telephony-utils-prd \
    qti_telephony_utils.xml \
    qti_telephony_utils_prd.xml

PRODUCT_BOOT_JARS += \
    telephony-ext

# Bluetooth
PRODUCT_PACKAGES += \
    audio.bluetooth.default \
    android.hardware.bluetooth.audio-impl

# Boot control
PRODUCT_PACKAGES += \
    android.hardware.boot-service.qti \
    android.hardware.boot-service.qti.recovery

# Camera
PRODUCT_PACKAGES += \
    libcamera2ndk_vendor

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.camera.flash-autofocus.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.flash-autofocus.xml \
    frameworks/native/data/etc/android.hardware.camera.front.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.front.xml \
    frameworks/native/data/etc/android.hardware.camera.full.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.full.xml \
    frameworks/native/data/etc/android.hardware.camera.raw.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.raw.xml

# Device-specific settings
PRODUCT_PACKAGES += \
    XiaomiParts

# Cromite SystemWebView (replaces AOSP webview and WebViewGoogle64)
PRODUCT_PACKAGES += \
    CromiteWebView \
    WebViewOverlayDizi

# Display (open-source QTI display + lights HALs, without vendor/qcom/common/vendor/display blob overlaps)
include vendor/qcom/opensource/commonsys-intf/display/config/display-interfaces-product.mk
include vendor/qcom/opensource/commonsys-intf/display/config/display-product-system.mk
include vendor/qcom/opensource/commonsys/display/config/display-product-commonsys.mk
-include hardware/qcom/display/config/display-board.mk
-include hardware/qcom/display/config/display-product.mk
# Do not ship CAF's init.qti.display_boot.{sh,rc}: it runs at post-fs-data for parrot
# (soc_id 638) and clobbers props/vendor.prop (re-enabling enable_rotator_ui=1 and
# enable_spec_fence=1, matching ruan-6.6 which omits display_boot).
PRODUCT_PACKAGES := $(filter-out init.qti.display_boot.sh init.qti.display_boot.rc,$(PRODUCT_PACKAGES))
-include vendor/qcom/opensource/lights/lights-vendor-product.mk

# Preserve dizi's tuned display/SF values in props/vendor.prop without colliding with display-product.mk,
# and drop legacy phase_offset_ns props incompatible with debug.sf.use_phase_offsets_as_durations=1.
DIZI_VENDOR_DISPLAY_PROP_KEYS := \
    debug.sf.auto_latch_unsignaled \
    debug.sf.disable_client_composition_cache \
    debug.sf.enable_advanced_sf_phase_offset \
    debug.sf.enable_gl_backpressure \
    debug.sf.enable_hwc_vds \
    debug.sf.high_fps_early_gl_phase_offset_ns \
    debug.sf.high_fps_early_phase_offset_ns \
    debug.sf.high_fps_late_app_phase_offset_ns \
    debug.sf.high_fps_late_sf_phase_offset_ns \
    debug.sf.latch_unsignaled \
    persist.sys.sf.color_mode \
    ro.surface_flinger.game_default_frame_rate_override \
    ro.surface_flinger.supports_background_blur \
    ro.surface_flinger.wcg_composition_dataspace \
    ro.surface_flinger.wcg_composition_pixel_format \
    vendor.display.disable_3d_adaptive_tm \
    vendor.display.disable_hw_recovery_dump \
    vendor.display.enable_display_extensions \
    vendor.display.enable_dpps_dynamic_fps \
    vendor.display.enable_early_wakeup \
    vendor.display.use_smooth_motion \
    vendor.display.vds_allow_hwc

PRODUCT_PROPERTY_OVERRIDES := $(filter-out $(addsuffix =%,$(DIZI_VENDOR_DISPLAY_PROP_KEYS)),$(PRODUCT_PROPERTY_OVERRIDES))
PRODUCT_DEFAULT_PROPERTY_OVERRIDES := $(filter-out $(addsuffix =%,$(DIZI_VENDOR_DISPLAY_PROP_KEYS)),$(PRODUCT_DEFAULT_PROPERTY_OVERRIDES))

$(call soong_config_set,qtidisplaycommonsys,gralloc_handle_has_no_custom_content_md_reserved_size,true)
$(call soong_config_set,qtidisplaycommonsys,gralloc_handle_has_no_ubwcp,true)

# DRM
PRODUCT_PACKAGES += \
    android.hardware.drm-service.clearkey

# Dynamic partitions
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Fastbootd
PRODUCT_PACKAGES += \
    fastbootd

# Graphics
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.opengles.aep.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.opengles.aep.xml \
    frameworks/native/data/etc/android.software.opengles.deqp.level-2021-03-01.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.opengles.deqp.level.xml

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.vulkan.compute-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.compute-0.xml \
    frameworks/native/data/etc/android.hardware.vulkan.level-1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.level-1.xml \
    frameworks/native/data/etc/android.hardware.vulkan.version-1_1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.version-1_1.xml \
    frameworks/native/data/etc/android.software.vulkan.deqp.level-2021-03-01.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.vulkan.deqp.level.xml

# GPS
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.location.gps.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.gps.xml

# Health
PRODUCT_PACKAGES += \
    android.hardware.health-service.qti \
    android.hardware.health-service.qti_recovery

# Init
PRODUCT_PACKAGES += \
    charger_fw_fstab.qti \
    fstab.qcom \
    init.dizi.rc \
    init.dizi.usb_attach.sh \
    init.qcom.rc \
    init.recovery.qcom.rc \
    init.target.rc \
    ueventd-odm.rc \
    ueventd.qcom.rc

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.qcom:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.qcom

# ION
$(call soong_config_set_bool,libion,legacy_impl,true)

# IPACM
$(call inherit-product, vendor/qcom/opensource/data-ipa-cfg-mgr/ipacm_vendor_product.mk)

# Keylayout
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/keylayout/Vendor_0022_Product_4e83.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/Vendor_0022_Product_4e83.kl \
    $(LOCAL_PATH)/configs/keylayout/parrot-qrd-snd-card_Button_Jack.kl:$(TARGET_COPY_OUT_ODM)/usr/keylayout/parrot-qrd-snd-card_Button_Jack.kl

# Keymint
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.keystore.app_attest_key.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.keystore.app_attest_key.xml

# Health (AOSPA ships vendor.lineage.health-service.default under vendor/aospa/interfaces/health)
PRODUCT_PACKAGES += \
    vendor.lineage.health-service.default

$(call soong_config_set_bool,lineage_health,charging_control_supports_bypass,false)

# Memtrack
PRODUCT_PACKAGES += \
    vendor.qti.hardware.memtrack-service

# Network
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.ipsec_tunnels.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.ipsec_tunnels.xml

# Overlay
PRODUCT_PACKAGES += \
    FrameworkOverlayDizi \
    LauncherOverlayDizi \
    SettingsOverlayDizi \
    SettingsProviderOverlayDizi \
    SystemUIOverlayDizi \
    WifiOverlayDizi

# Partitions
PRODUCT_PACKAGES += \
    vendor_bt_firmware_mountpoint \
    vendor_dsp_mountpoint \
    vendor_firmware_mnt_mountpoint \
    vendor_vm-system_mountpoint

# Pen
PRODUCT_PACKAGES += \
    DiziPen

# Task profiles (AOSPA device/qcom/common only copies task_profiles.json for 5.4)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/task_profiles/task_profiles.json:$(TARGET_COPY_OUT_VENDOR)/etc/task_profiles.json

# Sensors
PRODUCT_PACKAGES += \
    android.hardware.sensors-service.xiaomi-multihal \
    sensors.dynamic_sensor_hal

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/sensors/hals.conf:$(TARGET_COPY_OUT_VENDOR)/etc/sensors/hals.conf

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.sensor.compass.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.compass.xml \
    frameworks/native/data/etc/android.hardware.sensor.gyroscope.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.gyroscope.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepcounter.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepcounter.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepdetector.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepdetector.xml

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH) \
    hardware/google/interfaces \
    hardware/qcom/wlan/qcwcn \
    hardware/xiaomi \
    vendor/qcom/opensource/data-ipa-cfg-mgr \
    vendor/qcom/opensource/usb/etc

# Thermal
PRODUCT_PACKAGES += \
    android.hardware.thermal-service.qti

# Touchscreen
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml

# Update engine
PRODUCT_PACKAGES += \
    update_engine \
    update_engine_sideload \
    update_verifier

# Verified boot
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.verified_boot.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.verified_boot.xml

# WiFi (WCN6750 / qca6750 — NOT adrastea)
PRODUCT_PACKAGES += \
    android.hardware.wifi-service \
    wpa_cli \
    wpa_supplicant \
    wpa_supplicant.conf \
    hostapd \
    hostapd_cli \
    libwifi-hal-qcom

PRODUCT_PACKAGES += \
    firmware_wlan_mac.bin_symlink \
    firmware_WCNSS_qcom_cfg.ini_symlink

PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(LOCAL_PATH)/configs/wifi/qca6750,$(TARGET_COPY_OUT_VENDOR)/etc/wifi/qca6750) \
    $(LOCAL_PATH)/configs/wifi/p2p_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/p2p_supplicant_overlay.conf \
    $(LOCAL_PATH)/configs/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.wifi.direct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.direct.xml \
    frameworks/native/data/etc/android.hardware.wifi.passpoint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.passpoint.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml

# Tablet core features (app widgets, device admin, ...)
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/tablet_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/tablet_core_hardware.xml \
    $(LOCAL_PATH)/configs/permissions/privapp-permissions-dizipen.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/privapp-permissions-dizipen.xml

# Exclude face biometric feature (no hardware face sensor; avoids IVirtualHal polling loop)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/permissions/dizi_excluded_biometrics_features.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/dizi_excluded_biometrics_features.xml

# No telephony on the Wi-Fi model. ruan (device/xiaomi/ruan, the 5G model)
# inherits this file with DIZI_TELEPHONY := true.
ifneq ($(DIZI_TELEPHONY),true)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/permissions/dizi_excluded_telephony_features.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/dizi_excluded_telephony_features.xml
endif

# Vendor (ruan sets DIZI_VENDOR := ruan for its own blobs)
DIZI_VENDOR ?= dizi
$(call inherit-product, vendor/xiaomi/$(DIZI_VENDOR)/$(DIZI_VENDOR)-vendor.mk)

# Bring-up: trust a bench host's adb key on debuggable builds (DIZI_ADB_KEYS=<adb_keys file, relative to the source root>)
ifneq ($(TARGET_BUILD_VARIANT),user)
ifneq ($(DIZI_ADB_KEYS),)
PRODUCT_ADB_KEYS := $(DIZI_ADB_KEYS)
endif
endif
