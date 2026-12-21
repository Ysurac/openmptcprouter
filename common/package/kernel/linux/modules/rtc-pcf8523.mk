define KernelPackage/rtc-pcf8523
  SUBMENU:=RTC Real-Time Clock Support
  TITLE:=NXP PCF8523 RTC support
  DEFAULT:=m if ALL_KMODS && RTC_SUPPORT
  DEPENDS:=+kmod-i2c-core +kmod-regmap-i2c
  KCONFIG:=CONFIG_RTC_DRV_PCF8523 \
	CONFIG_RTC_CLASS=y
  FILES:=$(LINUX_DIR)/drivers/rtc/rtc-pcf8523.ko
  AUTOLOAD:=$(call AutoProbe,rtc-pcf8523)
endef

define KernelPackage/rtc-pcf8523/description
 Kernel module for NXP PCF8523 RTC chip (Adafruit PiRTC...).
endef

$(eval $(call KernelPackage,rtc-pcf8523))
