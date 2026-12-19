#
# Copyright (C) 2024 The LineageOS Project
# SPDX-FileCopyrightText: Paranoid Android
#
# SPDX-License-Identifier: Apache-2.0
#

ifeq (aospa_dizi,$(TARGET_PRODUCT))

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/aosp_base.mk)

# Wi-Fi-only tablet
TARGET_NO_TELEPHONY := true

# Inherit from dizi device configuration
$(call inherit-product, device/xiaomi/dizi/device.mk)

# Inherit from the AOSPA configuration
$(call inherit-product, vendor/aospa/target/product/aospa-target.mk)

PRODUCT_NAME := aospa_dizi
PRODUCT_DEVICE := dizi
PRODUCT_MANUFACTURER := Xiaomi
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := 2405CRPFDG

PRODUCT_SYSTEM_NAME := dizi_eea
PRODUCT_SYSTEM_DEVICE := dizi

PRODUCT_BUILD_PROP_OVERRIDES += \
    BuildDesc="dizi_eea-user 16 BP2A.250605.031.A3 OS3.0.303.0.WNSEUXM release-keys" \
    BuildFingerprint=Redmi/dizi_eea/dizi:16/BP2A.250605.031.A3/OS3.0.303.0.WNSEUXM:user/release-keys \
    DeviceName=$(PRODUCT_SYSTEM_DEVICE) \
    DeviceProduct=$(PRODUCT_SYSTEM_NAME) \
    SystemName=$(PRODUCT_SYSTEM_NAME)

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

# Boot animation resolution (AOSPA supports 720, 1080, 1440, 2160)
TARGET_BOOT_ANIMATION_RES := 1440

endif
