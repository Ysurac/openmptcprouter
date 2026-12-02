#!/bin/sh
#
# Copyright (C) 2017 OVH OverTheBox
# Copyright (C) 2017-2026 Ycarus (Yannick Chabanois) <ycarus@zugaina.org> for OpenMPTCProuter project
#
# This is free software, licensed under the GNU General Public License v3.
# See /LICENSE for more information.
#

set -e

umask 0022
unset GREP_OPTIONS SED

_get_repo() (
	mkdir -p "$1"
	cd "$1"
	[ -d .git ] || git init
	if git remote get-url origin >/dev/null 2>/dev/null; then
		git remote set-url origin "$2"
	else
		git remote add origin "$2"
	fi
	git fetch origin -f
	git fetch origin --tags -f
	git checkout -f "origin/$3" -B "build" 2>/dev/null || git checkout -f "$3" -B "build"
)

OMR_DIST=${OMR_DIST:-openmptcprouter}
OMR_HOST=${OMR_HOST:-$(curl -sS ifconfig.co)}
OMR_PORT=${OMR_PORT:-80}
OMR_KEEPBIN=${OMR_KEEPBIN:-no}
OMR_IMG=${OMR_IMG:-yes}
OMR_LOG=${OMR_LOG:-no}
#OMR_UEFI=${OMR_UEFI:-yes}
OMR_PARTSIZE=${OMR_PARTSIZE:-512}
OMR_PACKAGES=${OMR_PACKAGES:-full}
OMR_ALL_PACKAGES=${OMR_ALL_PACKAGES:-no}
OMR_TARGET=${OMR_TARGET:-x86_64}
OMR_TARGET_CONFIG="config-$OMR_TARGET"
UPSTREAM=${UPSTREAM:-no}
#SYSLOG=${SYSLOG:-busybox-syslogd}
#SYSLOG=${SYSLOG:-syslog-ng}
SYSLOG=${SYSLOG:-logd}
OMR_KERNEL=${OMR_KERNEL:-6.18}
SHORTCUT_FE=${SHORTCUT_FE:-no}
DISABLE_FAILSAFE=${DISABLE_FAILSAFE:-no}
#OMR_RELEASE=${OMR_RELEASE:-$(git describe --tags `git rev-list --tags --max-count=1` | sed 's/^\([0-9.]*\).*/\1/')}
#OMR_RELEASE=${OMR_RELEASE:-$(git tag --sort=committerdate | tail -1)}
OMR_RELEASE=${OMR_RELEASE:-$(git describe --tags `git rev-list --tags --max-count=1` | tail -1)}
OMR_REPO=${OMR_REPO:-http://$OMR_HOST:$OMR_PORT/release/$OMR_RELEASE-$OMR_KERNEL/$OMR_TARGET}

OMR_FEED_URL="${OMR_FEED_URL:-https://github.com/ysurac/openmptcprouter-feeds}"
OMR_FEED_SRC="${OMR_FEED_SRC:-develop}"

CUSTOM_FEED_URL="${CUSTOM_FEED_URL}"
CUSTOM_FEED_URL_BRANCH="${CUSTOM_FEED_URL_BRANCH:-main}"

OMR_OPENWRT=${OMR_OPENWRT:-default}
OMR_OPENWRT_GIT=${OMR_OPENWRT_GIT:-https://github.com}
OMR_FORCE_DSA=${OMR_FORCE_DSA:-0}

OMR_LIBC=${OMR_LIBC:-musl}

if [ ! -f "$OMR_TARGET_CONFIG" ]; then
	echo "Target $OMR_TARGET not found !"
	#exit 1
fi

# Package architecture, from the OpenWrt subtarget of the target config:
# a new device of a known subtarget gets the right package repository
OMR_SUBTARGET=$(sed -n 's/^CONFIG_TARGET_\([a-z0-9]*_[a-z0-9]*\)=y$/\1/p' "$OMR_TARGET_CONFIG" 2>/dev/null | head -n 1)
case "$OMR_SUBTARGET" in
	bcm27xx_bcm2709|ipq40xx_generic|mediatek_mt7623|sunxi_cortexa7)
		OMR_REAL_TARGET="arm_cortex-a7_neon-vfpv4" ;;
	bcm27xx_bcm2710|mediatek_filogic|mediatek_mt7622|mvebu_cortexa53|qualcommax_ipq807x)
		OMR_REAL_TARGET="aarch64_cortex-a53" ;;
	bcm27xx_bcm2711)
		OMR_REAL_TARGET="aarch64_cortex-a72" ;;
	bcm27xx_bcm2712)
		OMR_REAL_TARGET="aarch64_cortex-a76" ;;
	armsr_armv8|rockchip_armv8)
		OMR_REAL_TARGET="aarch64_generic" ;;
	ipq806x_generic)
		OMR_REAL_TARGET="arm_cortex-a15_neon-vfpv4" ;;
	mvebu_cortexa9)
		OMR_REAL_TARGET="arm_cortex-a9_vfpv3-d16" ;;
	ramips_mt7621)
		OMR_REAL_TARGET="mipsel_24kc" ;;
	x86_generic)
		OMR_REAL_TARGET="i386_pentium4" ;;
	x86_64)
		OMR_REAL_TARGET="x86_64" ;;
	*)
		OMR_REAL_TARGET=${OMR_TARGET} ;;
esac

if [ "$ONLY_PREPARE" != "yes" ]; then
	#_get_repo source https://github.com/ysurac/openmptcprouter-source "master"
	if [ "$OMR_OPENWRT" = "default" ]; then
		if [ "$OMR_KERNEL" = "6.18" ] || [ "$OMR_KERNEL" = "7.3" ] || [ "$OMR_KERNEL" = "7.4" ]; then
			# Kernels 7.3 and 7.4 use the same OpenWRT as 6.18, generic kernel patches are in 7.3/ and 7.4/
			_get_repo "$OMR_TARGET/${OMR_KERNEL}/source" ${OMR_OPENWRT_GIT}/openwrt/openwrt "93f90a53853b53b95cbbabf7405771c7218fd4c8"
			_get_repo feeds/${OMR_KERNEL}/packages ${OMR_OPENWRT_GIT}/openwrt/packages "7dc08e9f6b96c2fb8a09fe337b1a7a6bfafd1a71"
			_get_repo feeds/${OMR_KERNEL}/luci ${OMR_OPENWRT_GIT}/openwrt/luci "1854572d9ab6af8d09b03ed6d1dbf4a42425ff1f"
			_get_repo feeds/${OMR_KERNEL}/routing ${OMR_OPENWRT_GIT}/openwrt/routing "ea8633da9c461a9bdc62a0323439d31180762e03"
		fi
	elif [ "$OMR_OPENWRT" = "coolsnowwolfmix" ]; then
		_get_repo "$OMR_TARGET/${OMR_KERNEL}/source" ${OMR_OPENWRT_GIT}/coolsnowwolf/lede.git "master"
		_get_repo feeds/${OMR_KERNEL}/packages ${OMR_OPENWRT_GIT}/openwrt/packages "master"
		_get_repo feeds/${OMR_KERNEL}/luci ${OMR_OPENWRT_GIT}/openwrt/luci "master"
	elif [ "$OMR_OPENWRT" = "coolsnowwolf" ]; then
		_get_repo "$OMR_TARGET/${OMR_KERNEL}/source" ${OMR_OPENWRT_GIT}/coolsnowwolf/lede.git "master"
		_get_repo feeds/${OMR_KERNEL}/packages ${OMR_OPENWRT_GIT}/coolsnowwolf/packages "master"
		_get_repo feeds/${OMR_KERNEL}/luci ${OMR_OPENWRT_GIT}/coolsnowwolf/luci "master"
	elif [ "$OMR_OPENWRT" = "master" ]; then
		_get_repo "$OMR_TARGET/${OMR_KERNEL}/source" ${OMR_OPENWRT_GIT}/openwrt/openwrt "main"
		_get_repo feeds/${OMR_KERNEL}/packages ${OMR_OPENWRT_GIT}/openwrt/packages "main"
		_get_repo feeds/${OMR_KERNEL}/luci ${OMR_OPENWRT_GIT}/openwrt/luci "main"
		_get_repo feeds/${OMR_KERNEL}/routing ${OMR_OPENWRT_GIT}/openwrt/routing "main"
	else
		_get_repo "$OMR_TARGET/${OMR_KERNEL}/source" ${OMR_OPENWRT_GIT}/openwrt/openwrt "${OMR_OPENWRT}"
		_get_repo feeds/${OMR_KERNEL}/packages ${OMR_OPENWRT_GIT}/openwrt/packages "${OMR_OPENWRT}"
		_get_repo feeds/${OMR_KERNEL}/luci ${OMR_OPENWRT_GIT}/openwrt/luci "${OMR_OPENWRT}"
		_get_repo feeds/${OMR_KERNEL}/routing ${OMR_OPENWRT_GIT}/openwrt/routing "${OMR_OPENWRT}"
	fi
fi

if [ -z "$OMR_FEED" ]; then
	OMR_FEED=feeds/openmptcprouter
	[ "$ONLY_PREPARE" != "yes" ] && _get_repo "$OMR_FEED" "$OMR_FEED_URL" "$OMR_FEED_SRC"
fi

if [ -n "$CUSTOM_FEED_URL" ] && [ -z "$CUSTOM_FEED" ]; then
	CUSTOM_FEED=feeds/${OMR_KERNEL}/${OMR_DIST}
	[ "$ONLY_PREPARE" != "yes" ] && _get_repo "$CUSTOM_FEED" "$CUSTOM_FEED_URL" "$CUSTOM_FEED_URL_BRANCH"
fi

if [ -n "$1" ] && [ -f "$OMR_FEED/$1/Makefile" ]; then
	OMR_DIST=$1
	shift 1
fi

if [ "$OMR_KEEPBIN" = "no" ]; then 
	rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/bin"
fi
if [ "$ONLY_GET_REPO" = "yes" ]; then
	exit 0
fi
rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/files" "$OMR_TARGET/${OMR_KERNEL}/source/tmp"
#rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/mediatek/patches-4.14"
#rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/package/boot/uboot-mediatek"
#rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/package/boot/arm-trusted-firmware-mediatek"
echo "rm -rf $OMR_TARGET/${OMR_KERNEL}/source/package/boot/uboot-mvebu"
rm -rf "${OMR_TARGET}/${OMR_KERNEL}/source/package/boot/uboot-mvebu"

# Remove current dwarves directory to replace with fixed package
#rm -rf "${OMR_TARGET}/${OMR_KERNEL}/source/tools/dwarves"


	# There is many customization to support rutx and this seems to break other ipq40xx, so dirty workaround for now
#	[ -d "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx" ] && mv -f "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx.old"
#	cp -rf root/* "$OMR_TARGET/${OMR_KERNEL}/source"
	echo "cp -rf common/* $OMR_TARGET/${OMR_KERNEL}/source"
	cp -rf common/* "$OMR_TARGET/${OMR_KERNEL}/source"
	echo "cp -rf ${OMR_KERNEL}/* $OMR_TARGET/${OMR_KERNEL}/source"
	cp -rf ${OMR_KERNEL}/* "$OMR_TARGET/${OMR_KERNEL}/source"
#	rm -rf "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx"
#	mv -f "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx.old" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/ipq40xx"
if [ -n "$CUSTOM_FEED" ] && [ -d ${CUSTOM_FEED}/source/${OMR_TARGET}/${OMR_KERNEL} ]; then
	echo "Copy ${CUSTOM_FEED}/source/${OMR_TARGET}/${OMR_KERNEL}/* to $OMR_TARGET/${OMR_KERNEL}/source"
	cp -rf ${CUSTOM_FEED}/source/${OMR_TARGET}/${OMR_KERNEL}/* "$OMR_TARGET/${OMR_KERNEL}/source"
fi

cat >> "$OMR_TARGET/${OMR_KERNEL}/source/package/base-files/files/etc/banner" <<EOF
-----------------------------------------------------
 PACKAGE:     $OMR_DIST
 VERSION:     $OMR_RELEASE
 TARGET:      $OMR_TARGET
 ARCH:        $OMR_REAL_TARGET

 BUILD REPO:  $(git config --get remote.origin.url)
 BUILD DATE:  $(date -u)
-----------------------------------------------------
EOF

cat > "$OMR_TARGET/${OMR_KERNEL}/source/feeds.conf" <<EOF
src-link packages $(readlink -f feeds/${OMR_KERNEL}/packages)
src-link luci $(readlink -f feeds/${OMR_KERNEL}/luci)
src-link openmptcprouter $(readlink -f "$OMR_FEED")
EOF

if [ -n "$CUSTOM_FEED" ]; then
	echo "src-link ${OMR_DIST} $(readlink -f ${CUSTOM_FEED})" >> "$OMR_TARGET/${OMR_KERNEL}/source/feeds.conf"
fi

if [ "$OMR_KERNEL" != "6.18" ] && [ "$OMR_KERNEL" != "7.3" ] && [ "$OMR_KERNEL" != "7.4" ]; then
	if [ "$OMR_DIST" = "openmptcprouter" ]; then
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/opkg/files/customfeeds.conf" <<-EOF
		src/gz openwrt_luci http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/luci
		src/gz openwrt_packages http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/packages
		src/gz openwrt_base http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/base
		src/gz openwrt_routing http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/routing
		src/gz openwrt_telephony http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/telephony
		EOF
	elif [ -n "$OMR_PACKAGES_URL" ]; then
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/opkg/files/customfeeds.conf" <<-EOF
		src/gz openwrt_luci ${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/luci
		src/gz openwrt_packages ${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/packages
		src/gz openwrt_base ${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/base
		src/gz openwrt_routing ${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/routing
		src/gz openwrt_telephony ${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/telephony
		EOF
	else
	#	cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/opkg/files/customfeeds.conf" <<-EOF
	#	src/gz openwrt_luci http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/luci
	#	src/gz openwrt_packages http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/packages
	#	src/gz openwrt_base http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/base
	#	src/gz openwrt_routing http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/routing
	#	src/gz openwrt_telephony http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/telephony
	#	EOF
		# Force use of opkg ipk packages
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/opkg/files/customfeeds.conf" <<-EOF
		src/gz openwrt_luci http://downloads.openwrt.org/releases/packages-24.10/${OMR_REAL_TARGET}/luci
		src/gz openwrt_packages http://downloads.openwrt.org/releases/packages-24.10/${OMR_REAL_TARGET}/packages
		src/gz openwrt_base http://downloads.openwrt.org/releases/packages-24.10/${OMR_REAL_TARGET}/base
		src/gz openwrt_routing http://downloads.openwrt.org/releases/packages-24.10/${OMR_REAL_TARGET}/routing
		src/gz openwrt_telephony http://downloads.openwrt.org/releases/packages-24.10/${OMR_REAL_TARGET}/telephony
		EOF
	fi
else
	if [ "$OMR_DIST" = "openmptcprouter" ]; then
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/apk/files/customfeeds.list" <<-EOF
		http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/luci/packages.adb
		http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/packages/packages.adb
		http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/base/packages.adb
		http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/routing/packages.adb
		http://packages.openmptcprouter.com/${OMR_RELEASE}/${OMR_REAL_TARGET}/telephony/packages.adb
		EOF
	elif [ -n "$OMR_PACKAGES_URL" ]; then
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/apk/files/customfeeds.list" <<-EOF
		${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/luci/packages.adb
		${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/packages/packages.adb
		${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/base/packages.adb
		${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/routing/packages.adb
		${OMR_PACKAGES_URL}/${OMR_RELEASE}/${OMR_REAL_TARGET}/telephony/packages.adb
		EOF
	else
		cat > "$OMR_TARGET/${OMR_KERNEL}/source/package/system/apk/files/customfeeds.list" <<-EOF
		http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/luci/packages.adb
		http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/packages/packages.adb
		http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/base/packages.adb
		http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/routing/packages.adb
		http://downloads.openwrt.org/snapshots/packages/${OMR_REAL_TARGET}/telephony/packages.adb
		EOF
	fi

fi

if [ -f $OMR_TARGET_CONFIG ]; then
	cat "$OMR_TARGET_CONFIG" config -> "$OMR_TARGET/${OMR_KERNEL}/source/.config" <<-EOF
	CONFIG_IMAGEOPT=y
	CONFIG_VERSIONOPT=y
	CONFIG_VERSION_DIST="$OMR_DIST"
	CONFIG_VERSION_REPO="$OMR_REPO"
	CONFIG_VERSION_NUMBER="${OMR_RELEASE}-${OMR_KERNEL}"
	EOF
else
	cat config -> "$OMR_TARGET/${OMR_KERNEL}/source/.config" <<-EOF
	CONFIG_IMAGEOPT=y
	CONFIG_VERSIONOPT=y
	CONFIG_VERSION_DIST="$OMR_DIST"
	CONFIG_VERSION_REPO="$OMR_REPO"
	CONFIG_VERSION_NUMBER="${OMR_RELEASE}-${OMR_FEED_SRC}-$(git -C "$OMR_FEED" rev-parse --short HEAD)"
	EOF
fi
#if [ "${OMR_KERNEL}" = "5.14" ]; then
#	echo 'CONFIG_KERNEL_GIT_CLONE_URI="https://github.com/multipath-tcp/mptcp_net-next.git"' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
#	echo 'CONFIG_KERNEL_GIT_REF="78828adaef8fe9b69f9a8c4b60f74b01c5a31c7a"' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
#fi
if [ "$OMR_ALL_PACKAGES" = "yes" ]; then
	echo 'CONFIG_ALL=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo 'CONFIG_ALL_NONSHARED=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi
if [ "$OMR_IMG" = "yes" ] && [ "$OMR_TARGET" = "x86_64" ]; then
	echo 'CONFIG_VDI_IMAGES=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo 'CONFIG_VMDK_IMAGES=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo 'CONFIG_VHDX_IMAGES=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo 'CONFIG_QCOW2_IMAGES=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$OMR_TARGET" = "x86" ] || [ "$OMR_TARGET" = "x86_64" ] || [ "$OMR_TARGET" = "r2s" ] || [ "$OMR_TARGET" = "r3s" ] || [ "$OMR_TARGET" = "r4s" ] || [ "$OMR_TARGET" = "r5s" ] || [ "$OMR_TARGET" = "r5c" ] || [ "$OMR_TARGET" = "rockchip-armv8" ] || [ "$OMR_TARGET" = "rpi2" ] || [ "$OMR_TARGET" = "rpi3" ] || [ "$OMR_TARGET" = "rpi4" ] || [ "$OMR_TARGET" = "rpi5" ] || [ "$OMR_TARGET" = "espressobin" ]; then
	echo "CONFIG_TARGET_ROOTFS_PARTSIZE=${OMR_PARTSIZE}" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$OMR_LOG" = "yes" ]; then 
	echo 'CONFIG_BUILD_LOG=y' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$DISABLE_FAILSAFE" = "yes" ]; then
	rm -f "$OMR_TARGET/${OMR_KERNEL}/source/package/base-files/files/lib/preinit/30_failsafe_wait"
	rm -f "$OMR_TARGET/${OMR_KERNEL}/source/package/base-files/files/lib/preinit/40_run_failsafe_hook"
fi

echo "CONFIG_PACKAGE_${OMR_DIST}-${OMR_PACKAGES}=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"

if [ "$SYSLOG" = "busybox-syslogd" ]; then
	echo "CONFIG_BUSYBOX_CONFIG_FEATURE_SYSLOG=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_FEATURE_SYSLOGD_CFG=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_FEATURE_SYSLOGD_PRECISE_TIMESTAMP=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_FEATURE_SYSLOGD_READ_BUFFER_SIZE=256" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_FEATURE_REMOTE_LOG=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_SYSLOGD=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_BUSYBOX_CONFIG_LOGREAD=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_syslogd=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
elif [ "$SYSLOG" = "syslog-ng" ]; then
	echo "CONFIG_DEFAULT_syslog-ng=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_syslog-ng=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
elif [ "$SYSLOG" = "logd" ]; then
	echo "CONFIG_DEFAULT_logd=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_logd=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$OMR_LIBC" = "glibc" ]; then
	echo "CONFIG_LIBC_USE_GLIBC=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "# CONFIG_LIBC_MUSL is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_USE_GLIBC=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo 'CONFIG_LIBC="glibc"' >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$SHORTCUT_FE" = "yes" ]; then
	echo "CONFIG_PACKAGE_kmod-fast-classifier=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_kmod-shortcut-fe=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_kmod-shortcut-fe-cm=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_shortcut-fe-drv=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
else
	echo "# CONFIG_PACKAGE_kmod-fast-classifier is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "# CONFIG_PACKAGE_kmod-shortcut-fe-cm is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "# CONFIG_PACKAGE_kmod-shortcut-fe is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "# CONFIG_PACKAGE_shortcut-fe is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi
if [ "$OMR_TARGET" != "x86_64" ] && [ "$OMR_TARGET" != "x86" ]; then
#	echo "# CONFIG_PACKAGE_kmod-r8125 is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
#	echo "# CONFIG_PACKAGE_kmod-r8168 is not set" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	echo "CONFIG_PACKAGE_kmod-r8168=m" >> "$OMR_TARGET/${OMR_KERNEL}/source/.config"
fi

if [ "$OMR_TARGET" = "bpi-r1" -a "$OMR_OPENWRT" = "master" ]; then
	# We disable mc in master, because it leads to unknown compilation errors on bpi-r1 target
	# No time to check this, now, cause i am focused on make this target work
	# Maybe someone can do this later	
	echo -n "Disabling error causing midnight commander (mc) package..."
	sed -i "s/CONFIG_PACKAGE_mc=y/# CONFIG_PACKAGE_mc is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	sed -i "s/CONFIG_MC_EDITOR=y/# CONFIG_MC_EDITOR is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	sed -i "s/CONFIG_MC_SUBSHELL=y/# CONFIG_MC_SUBSHELL is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	sed -i "s/CONFIG_MC_CHARSET=y/# CONFIG_MC_CHARSET is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
	sed -i "s/CONFIG_MC_VFS=y/# CONFIG_MC_VFS is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"	
	echo "done"
	# 2021-03-05 Oliver Welter <oliver@welter.rocks>
fi

if [ "$OMR_TARGET" = "bpi-r1" ]; then
	if [ "$OMR_FORCE_DSA" = "1" ]; then
		# Remove support for swconfig
		echo -n "Removing swconfig support from openwrt config..."
		for i in DEFAULT_swconfig PACKAGE_swconfig PACKAGE_kmod-swconfig; do
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
		done
		echo "done"
		echo -n "Removing B53 swconfig support from kernel $OMR_KERNEL..."
		for i in SWCONFIG_B53 SWCONFIG_B53_PHY_DRIVER SWCONFIG_LEDS LED_TRIGGER_PHY SWCONFIG_B53_PHY_FIXUP SWCONFIG_B53_SPI_DRIVER SWCONFIG_B53_MMAP_DRIVER SWCONFIG_B53_SRAB_DRIVER; do
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/config-${OMR_KERNEL}"
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}"
		done
		echo "done"

		# Add support for distributed switch architecture
		echo -n "Adding B53 DSA support to kernel ${OMR_KERNEL}..."		
		for i in B53 B53_MDIO_DRIVER BRIDGE_VLAN_FILTERING MDIO_BUS_MUX_MULTIPLEXER NET_DSA NET_DSA_TAG_8021Q NET_DSA_TAG_BRCM NET_DSA_TAG_BRCM_PREPEND; do
			check_sunxi_config=`grep "CONFIG_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/config-${OMR_KERNEL}" || true`
			check_cortexa7_config=`grep "CONFIG_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}" || true`
			
			[ "$check_sunxi_config" = "" -a "$check_cortexa7_config" = "" ] && echo "CONFIG_${i}=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}"
		done
		echo "done"

		# Create DSA port map file (will be filled on first boot, by uci-defaults and tells the system, that it is in DSA mode)
		touch "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/base-files/etc/dsa.map"
		
		# Remove the b53 hack in preinit
		rm -f "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/base-files/lib/preinit/03_b53_hack.sh"
	else
		# Remove ip-bridge
		echo -n "Removing ip-bridge support from openwrt config..."
		for i in PACKAGE_ip-bridge; do
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/.config"
		done
		echo "done"

		# Remove swconfig parts
		echo -n "Removing unneeded B53 swconfig parts from kernel ${OMR_KERNEL}..."
		for i in SWCONFIG_B53_PHY_FIXUP SWCONFIG_B53_SPI_DRIVER SWCONFIG_B53_MMAP_DRIVER SWCONFIG_B53_SRAB_DRIVER; do
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/config-${OMR_KERNEL}"
			sed -i "s/CONFIG_${i}/# CONFIG_${i} is not set/" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}"
		done
		echo "done"
	fi
		
	# Add led support
	echo -n "Adding LED TRIGGER support to kernel ${OMR_KERNEL}..."
	if [ "$OMR_FORCE_DSA" != "1" ]; then
		for i in SWCONFIG_LEDS LED_TRIGGER_PHY; do
			check_sunxi_config=`grep "CONFIG_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/config-${OMR_KERNEL}" || true`
			check_cortexa7_config=`grep "CONFIG_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}" || true`

			[ "$check_sunxi_config" = "" -a "$check_cortexa7_config" = "" ] && echo "CONFIG_${i}=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}"
		done
	fi
	for i in TIMER ONESHOT DISK MTD HEARTBEAT BACKLIGHT CPU ACTIVITY GPIO DEFAULT_ON TRANSIENT CAMERA PANIC NETDEV PATTERN AUDIO; do
		check_sunxi_config=`grep "CONFIG_LEDS_TRIGGER_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/config-${OMR_KERNEL}" || true`
		check_cortexa7_config=`grep "CONFIG_LEDS_TRIGGER_${i}=y" "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}" || true`

		[ "$check_sunxi_config" = "" -a "$check_cortexa7_config" = "" ] && echo "CONFIG_LEDS_TRIGGER_${i}=y" >> "$OMR_TARGET/${OMR_KERNEL}/source/target/linux/sunxi/cortexa7/config-${OMR_KERNEL}"
	done
	echo "done"
fi

cd "$OMR_TARGET/${OMR_KERNEL}/source"

#if [ "$OMR_UEFI" = "yes" ] && [ "$OMR_TARGET" = "x86_64" ]; then 
#	echo "Checking if UEFI patch is set or not"
#	if [ "$(grep 'EFI_IMAGES' target/linux/x86/image/Makefile)" = "" ]; then
#		patch -N -p1 -s < ../../../patches/uefi.patch
#	fi
#	echo "Done"
#else
#	if [ "$(grep 'EFI_IMAGES' target/linux/x86/image/Makefile)" != "" ]; then
#		patch -N -R -p1 -s < ../../../patches/uefi.patch
#	fi
#fi

#if [ "$OMR_TARGET" = "x86_64" ]; then 
#	echo "Checking if Hyper-V patch is set or not"
#	if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/images.patch; then
#		patch -N -p1 -s < ../../../patches/images.patch
#	fi
#	echo "Done"
#fi

if [ "$OMR_KERNEL" != "6.18" ] && [ "$OMR_KERNEL" != "7.3" ] && [ "$OMR_KERNEL" != "7.4" ]; then
	echo "Checking if No check patch is set or not"
	if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/nocheck.patch; then
		echo "apply..."
		patch -N -p1 -s < ../../../patches/nocheck.patch
	fi
	echo "Done"
else
	echo "Checking if No check patch is set or not"
	if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/nocheck.6.6.patch; then
		echo "apply..."
		patch -N -p1 -s < ../../../patches/nocheck.6.6.patch
	fi
	echo "Done"
fi

if [ "$OMR_KERNEL" != "6.18" ] && [ "$OMR_KERNEL" != "7.3" ] && [ "$OMR_KERNEL" != "7.4" ]; then
	echo "Checking if Nanqinlang patch is set or not"
	if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/nanqinlang.patch; then
		echo "apply..."
		patch -N -p1 -s < ../../../patches/nanqinlang.patch
	fi
	echo "Done"
fi

echo "Checking if Meson patch is set or not"
echo "Done"

#echo "Checking if remove_abi patch is set or not"
#if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/remove_abi.patch; then
#	echo "apply..."
#	patch -N -p1 -s < ../../../patches/remove_abi.patch
#fi
#echo "Done"

echo "Checking if smsc75xx patch is set or not"
if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/smsc75xx.patch; then
	echo "apply..."
	patch -N -p1 -s < ../../../patches/smsc75xx.patch
fi
echo "Done"

#echo "Checking if ipt-nat patch is set or not"
#if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/ipt-nat6.patch; then
#	echo "apply..."
#	patch -N -p1 -s < ../../../patches/ipt-nat6.patch
#fi
#echo "Done"

#echo "Checking if opkg install arguement too long patch is set or not"
#if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/package-too-long.patch; then
#	echo "apply..."
#	patch -N -p1 -s < ../../../patches/package-too-long.patch
#fi
#echo "Done"

#echo "Download via IPv4"
#if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/download-ipv4.patch; then
#	patch -N -p1 -s < ../../../patches/download-ipv4.patch
#fi
#echo "Done"

#echo "Remove check rsync"
#if [ "$(grep rsync include/prereq-build.mk)" != "" ]; then
#	patch -N -p1 -s < ../../../patches/check-rsync.patch
#fi
#echo "Done"

if [ -f package/boot/uboot-rockchip/patches/100-rockchip-rk3328-Add-support-for-FriendlyARM-NanoPi-R.patch ]; then
	rm -f package/boot/uboot-rockchip/patches/100-rockchip-rk3328-Add-support-for-FriendlyARM-NanoPi-R.patch
fi

#echo "Patch protobuf wrong hash"
#patch -N -R -p1 -s < ../../../patches/protobuf_hash.patch
#echo "Done"

#echo "Remove gtime dependency"
#if ! patch -Rf -N -p1 -s --dry-run < ../../../patches/gtime.patch; then
#	patch -N -p1 -s < ../../../patches/gtime.patch
#fi
#echo "Done"

echo "Add Teltonika RUTX devices to ipq40xx"
# Image definitions and DTS are in common/target/linux/ipq40xx, the boards
# share the teltonika,rutx50 cases of the upstream base-files scripts
if ! grep -q "generic-teltonika.mk" target/linux/ipq40xx/image/Makefile; then
	sed -i 's/^include generic-tp-link.mk$/&\ninclude generic-teltonika.mk/' target/linux/ipq40xx/image/Makefile
fi
grep -q "generic-teltonika.mk" target/linux/ipq40xx/image/Makefile || echo "WARNING: RUTX images not hooked in target/linux/ipq40xx/image/Makefile"
RUTX_BOARDS="teltonika,rutx08|teltonika,rutx09|teltonika,rutx09-stm32|teltonika,rutx10|teltonika,rutx10-stm32|teltonika,rutx11|teltonika,rutx11-stm32|teltonika,rutx12|teltonika,rutx12-stm32|teltonika,rutx14|teltonika,rutx14-stm32|teltonika,rutx50-v4"
for rutx_file in etc/board.d/02_network etc/hotplug.d/firmware/11-ath10k-caldata lib/preinit/05_set_iface_mac_ipq40xx.sh lib/upgrade/platform.sh; do
	rutx_file="target/linux/ipq40xx/base-files/$rutx_file"
	grep -q "teltonika,rutx50-v4" "$rutx_file" || sed -i "s/teltonika,rutx50\([|)]\)/teltonika,rutx50|${RUTX_BOARDS}\1/" "$rutx_file"
	grep -q "teltonika,rutx50-v4" "$rutx_file" || echo "WARNING: RUTX boards not added to $rutx_file"
done
echo "Done"

echo "Add Teltonika RUTM devices to ramips"
# Image definitions and DTS are in common/target/linux/ramips, each board joins
# the case of the upstream RUTM board (rutm11/30/50) it is closest to
if ! grep -q "mt7621-teltonika.mk" target/linux/ramips/image/mt7621.mk; then
	sed -i 's/^include \.\/common-tp-link\.mk$/&\ninclude .\/mt7621-teltonika.mk/' target/linux/ramips/image/mt7621.mk
fi
grep -q "mt7621-teltonika.mk" target/linux/ramips/image/mt7621.mk || echo "WARNING: RUTM images not hooked in target/linux/ramips/image/mt7621.mk"
# The kernel is in a UBI volume, the 4096k of Device/nand is only a check and the OMR kernel is bigger
if ! grep -A1 "^  KERNEL_IN_UBI := 1$" target/linux/ramips/image/mt7621.mk | grep -q "^  KERNEL_SIZE := 8192k$"; then
	sed -i '/^define Device\/teltonika_rutm_common$/,/^endef$/s/^  KERNEL_IN_UBI := 1$/&\n  KERNEL_SIZE := 8192k/' target/linux/ramips/image/mt7621.mk
fi
grep -A1 "^  KERNEL_IN_UBI := 1$" target/linux/ramips/image/mt7621.mk | grep -q "^  KERNEL_SIZE := 8192k$" || echo "WARNING: RUTM kernel size not raised in target/linux/ramips/image/mt7621.mk"
RUTM_MODEM="teltonika,rutm09|teltonika,rutm12|teltonika,rutm13|teltonika,rutm16|teltonika,rutm20|teltonika,rutm51|teltonika,rutm52|teltonika,rutm54|teltonika,rutm54-v4|teltonika,rutm55|teltonika,rutm56|teltonika,rutm59"
while read -r rutm_file rutm_anchor rutm_boards; do
	rutm_file="target/linux/ramips/mt7621/base-files/$rutm_file"
	rutm_first="${rutm_boards%%|*}"
	grep -q "${rutm_first}[|)]" "$rutm_file" || sed -i "s/${rutm_anchor}\([|)]\)/${rutm_anchor}|${rutm_boards}\1/" "$rutm_file"
	grep -q "${rutm_first}[|)]" "$rutm_file" || echo "WARNING: RUTM boards not added to $rutm_file"
done <<EOF
lib/upgrade/platform.sh teltonika,rutm50 teltonika,rutm08|teltonika,rutm10|$RUTM_MODEM
etc/init.d/bootcount teltonika,rutm50 teltonika,rutm08|teltonika,rutm10|$RUTM_MODEM
etc/board.d/03_gpio_switches teltonika,rutm50 $RUTM_MODEM
etc/board.d/02_network teltonika,rutm11 teltonika,rutm08|teltonika,rutm09|teltonika,rutm10|teltonika,rutm13|teltonika,rutm55
etc/board.d/02_network teltonika,rutm30 teltonika,rutm20
EOF
echo "Done"

NOT_SUPPORTED="0"

if [ "$OMR_KERNEL" = "6.18" ]; then
	echo "Set to kernel 6.18 for x86 arch"
	find target/linux/x86 -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.6%KERNEL_PATCHVER:=6.18%g' {} \;
	find target/linux/x86 -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "Set to kernel 6.18 for mediatek"
	find target/linux/mediatek -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "Set to kernel 6.18 for bcm27xx"
	find target/linux/bcm27xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "Set to kernel 6.18 for qualcommax"
	find target/linux/qualcommax -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "Set to kernel 6.18 for ipq40xx"
	find target/linux/ipq40xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "Set to kernel 6.18 for ipq806x"
	find target/linux/ipq806x -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.12%KERNEL_PATCHVER:=6.18%g' {} \;
	echo "Done"
	echo "CONFIG_VERSION_CODE=6.18" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-meraki-mx100 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-nct5104d is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8168 is not set" >> ".config"
#	echo "# CONFIG_PACKAGE_kmod-r8125 is not set" >> ".config"
#	echo "# CONFIG_PACKAGE_kmod-r8125-rss is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126-rss is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-cryptodev is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-trelay is not set" >> ".config"
	echo "# CONFIG_PACKAGE_464xlat is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-nat46 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-ath10k-ct-smallbuffers is not set" >> ".config"
	if [ "$OMR_TARGET" != "ubnt-erx" ] && [ "$OMR_TARGET" != "r7800" ] && [ "$OMR_TARGET" != "bpi-r1" ] && [ "$OMR_TARGET" != "bpi-r2" ]; then
		echo "CONFIG_BPF_TOOLCHAIN=y" >> ".config"
		echo "CONFIG_BPF_TOOLCHAIN_HOST=y" >> ".config"
		echo "CONFIG_KERNEL_BPF_EVENTS=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES=y" >> ".config"
		echo "# CONFIG_KERNEL_DEBUG_INFO_REDUCED is not set" >> ".config"
		echo "CONFIG_KERNEL_MODULE_ALLOW_BTF_MISMATCH=y" >> ".config"
	else
		echo "CONFIG_BPF_TOOLCHAIN_NONE=y" >> ".config"
		rm -f target/linux/generic/hack-6.18/999-mptcp-bpf-scheduler.patch
	fi
	echo 'CONFIG_EXTRA_OPTIMIZATION="-fno-caller-saves -fno-plt -Wno-stringop-truncation -Wno-stringop-overread -Wno-calloc-transposed-args -Wno-error=int-conversion"' >> ".config"
	# Remove for now packages that doesn't compile
	#rm -rf package/kernel/mt76
	rm -rf package/kernel/rtl8812au-ct
	rm -rf package/kernel/r8101
	rm -rf package/utils/bcm27xx-utils
	# Remove not needed patches
	# Already included in kernel 6.18.65
	rm -f target/linux/generic/backport-6.18/500-v6.19-ksmbd-server-avoid-busy-polling-in-accept-loop.patch
	rm -f target/linux/generic/backport-6.18/504-v7.3-ksmbd-fix-listener-task-lifetime-on-netdev-events.patch
	rm -f target/linux/generic/backport-6.18/706-04-v7.3-netfilter-flowtable-use-the-vlan-id-not-the-full-tci.patch
	rm -f target/linux/generic/pending-6.18/880-leds-st1202-add-hardware-accelerated-blink-support.patch
	rm -f target/linux/mvebu/patches-6.18/303-mvebu-armada-38x-errata.patch
	rm -f target/linux/rockchip/patches-6.18/104-phy-rockchip-naneng-combphy-Fix-TX-detect-RX.patch
	# Already included in kernel 6.18.66
	rm -f target/linux/generic/pending-6.18/793-01-net-ethernet-mtk_wed-skip-ring-reset-in-wdma_tx_ring.patch
	rm -f target/linux/generic/pending-6.18/793-02-net-ethernet-mtk_wed-fix-reset-condition-for-rx-wdma.patch
	rm -f target/linux/generic/pending-6.18/793-03-net-ethernet-mtk_wed-free-up-rings-during-detach.patch
	rm -f target/linux/generic/pending-6.18/793-04-net-ethernet-mtk_wed-setup-WDMA_RING_TX-0-for-non-DB.patch
	#rm -f package/kernel/mac80211/patches/build/200-Revert-wifi-iwlwifi-Use-generic-thermal_zone_get_tri.patch
	#rm -f package/kernel/mac80211/patches/build/210-revert-split-op.patch
	#rm -f package/kernel/mac80211/patches/subsys/301-mac80211-sta-randomize-BA-session-dialog-token-alloc.patch
	#rm -f package/kernel/mac80211/patches/build/240-backport_genl_split_ops.patch
	#rm -f package/kernel/mac80211/patches/build/250-backport_iwlwifi_thermal.patch
	#rm -f package/kernel/rtl8812au-ct/patches/099-cut-linkid-linux-version-code-conditionals.patch
	#rm -f package/kernel/rtl8812au-ct/patches/100-api_update.patch
	#echo 'CONFIG_KERNEL_GIT_CLONE_URI="https://github.com/multipath-tcp/mptcp_net-next.git"' >> ".config"
	#echo 'CONFIG_KERNEL_GIT_REF="92590173530711151d50d13b145a9621b5e8d239"' >> ".config"
	#rm -f target/linux/generic/pending-6.12/510-block-add-uImage.FIT-subimage-block-driver.patch
	#rm -f target/linux/generic/hack-6.12/735-net-phy-realtek-rtl8261n.patch
	#rm -f target/linux/generic/backport-6.12/753-v6.15-net-ethernet-mediatek-add-EEE-support.patch
	#rm -f target/linux/generic/pending-6.12/738-01-net-ethernet-mtk_eth_soc-reduce-rx-ring-size-for-older.patch
	#rm -f target/linux/generic/pending-6.12/454-nvmem-implement-block-NVMEM-provider.patch
	#rm -f toolchain/musl/patches/100-tools-Rework-adding-of-CFI-annotations.patch
	echo 'CONFIG_PACKAGE_apk-openssl=y' >> ".config"
	if [ ! -d target/linux/`sed -nE 's/CONFIG_TARGET_([a-z0-9]*)=y/\1/p' ".config" | tr -d "\n"`/patches-6.18 ]; then
		echo "Sorry but kernel 6.18 is not supported on your arch yet"
		NOT_SUPPORTED="1"
	fi
fi
if [ "$OMR_KERNEL" = "7.3" ]; then
	echo "Set to kernel 7.3 for x86 arch"
	find target/linux/x86 -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for armsr"
	find target/linux/armsr -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for mediatek"
	find target/linux/mediatek -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for bcm27xx"
	find target/linux/bcm27xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	# vc04_services drivers moved out of staging in rpi-7.3.y
	sed -i -e 's%staging/vc04_services/bcm2835-isp/%media/platform/broadcom/bcm2835-isp/%' \
		-e 's%staging/vc04_services/vc-sm-cma/%platform/raspberrypi/vc-sm-cma/%' \
		-e 's%staging/vc04_services/vchiq-mmal/%platform/raspberrypi/vchiq-mmal/%' target/linux/bcm27xx/modules/video.mk
	echo "Done"
	echo "Set to kernel 7.3 for qualcommax"
	find target/linux/qualcommax -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for ipq40xx"
	find target/linux/ipq40xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for ipq806x"
	find target/linux/ipq806x -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for mvebu"
	find target/linux/mvebu -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for rockchip"
	find target/linux/rockchip -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for sunxi"
	find target/linux/sunxi -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "Set to kernel 7.3 for ramips"
	find target/linux/ramips -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.3%g' {} \;
	echo "Done"
	echo "CONFIG_VERSION_CODE=7.3" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-meraki-mx100 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-nct5104d is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8168 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126-rss is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-cryptodev is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-trelay is not set" >> ".config"
	echo "# CONFIG_PACKAGE_464xlat is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-nat46 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-ath10k-ct-smallbuffers is not set" >> ".config"
	if [ "$OMR_TARGET" != "ubnt-erx" ] && [ "$OMR_TARGET" != "r7800" ] && [ "$OMR_TARGET" != "bpi-r1" ] && [ "$OMR_TARGET" != "bpi-r2" ]; then
		echo "CONFIG_BPF_TOOLCHAIN=y" >> ".config"
		echo "CONFIG_BPF_TOOLCHAIN_HOST=y" >> ".config"
		echo "CONFIG_KERNEL_BPF_EVENTS=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES=y" >> ".config"
		echo "# CONFIG_KERNEL_DEBUG_INFO_REDUCED is not set" >> ".config"
		echo "CONFIG_KERNEL_MODULE_ALLOW_BTF_MISMATCH=y" >> ".config"
	else
		echo "CONFIG_BPF_TOOLCHAIN_NONE=y" >> ".config"
		rm -f target/linux/generic/hack-7.3/999-mptcp-bpf-scheduler.patch
	fi
	echo 'CONFIG_EXTRA_OPTIMIZATION="-fno-caller-saves -fno-plt -Wno-stringop-truncation -Wno-stringop-overread -Wno-calloc-transposed-args -Wno-error=int-conversion"' >> ".config"
	# Remove for now packages that doesn't compile
	rm -rf package/kernel/rtl8812au-ct
	rm -rf package/kernel/r8101
	rm -rf package/utils/bcm27xx-utils
	echo 'CONFIG_PACKAGE_apk-openssl=y' >> ".config"
	if [ ! -d target/linux/`sed -nE 's/CONFIG_TARGET_([a-z0-9]*)=y/\1/p' ".config" | tr -d "\n"`/patches-7.3 ]; then
		echo "Sorry but kernel 7.3 is not supported on your arch yet"
		NOT_SUPPORTED="1"
	fi
fi
if [ "$OMR_KERNEL" = "7.4" ]; then
	echo "Set to kernel 7.4 for x86 arch"
	find target/linux/x86 -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for armsr"
	find target/linux/armsr -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for mediatek"
	find target/linux/mediatek -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for bcm27xx"
	find target/linux/bcm27xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	# vc04_services drivers moved out of staging in rpi-7.4.y
	sed -i -e 's%staging/vc04_services/bcm2835-isp/%media/platform/broadcom/bcm2835-isp/%' \
		-e 's%staging/vc04_services/vc-sm-cma/%platform/raspberrypi/vc-sm-cma/%' \
		-e 's%staging/vc04_services/vchiq-mmal/%platform/raspberrypi/vchiq-mmal/%' target/linux/bcm27xx/modules/video.mk
	echo "Done"
	echo "Set to kernel 7.4 for qualcommax"
	find target/linux/qualcommax -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for ipq40xx"
	find target/linux/ipq40xx -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for ipq806x"
	find target/linux/ipq806x -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for mvebu"
	find target/linux/mvebu -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for rockchip"
	find target/linux/rockchip -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for sunxi"
	find target/linux/sunxi -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "Set to kernel 7.4 for ramips"
	find target/linux/ramips -type f -name Makefile -exec sed -i 's%KERNEL_PATCHVER:=6.18%KERNEL_PATCHVER:=7.4%g' {} \;
	echo "Done"
	echo "CONFIG_VERSION_CODE=7.4" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-meraki-mx100 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-gpio-nct5104d is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8168 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-r8126-rss is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-button-hotplug is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-cryptodev is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-trelay is not set" >> ".config"
	echo "# CONFIG_PACKAGE_464xlat is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-nat46 is not set" >> ".config"
	echo "# CONFIG_PACKAGE_kmod-ath10k-ct-smallbuffers is not set" >> ".config"
	if [ "$OMR_TARGET" != "ubnt-erx" ] && [ "$OMR_TARGET" != "r7800" ] && [ "$OMR_TARGET" != "bpi-r1" ] && [ "$OMR_TARGET" != "bpi-r2" ]; then
		echo "CONFIG_BPF_TOOLCHAIN=y" >> ".config"
		echo "CONFIG_BPF_TOOLCHAIN_HOST=y" >> ".config"
		echo "CONFIG_KERNEL_BPF_EVENTS=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF=y" >> ".config"
		echo "CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES=y" >> ".config"
		echo "# CONFIG_KERNEL_DEBUG_INFO_REDUCED is not set" >> ".config"
		echo "CONFIG_KERNEL_MODULE_ALLOW_BTF_MISMATCH=y" >> ".config"
	else
		echo "CONFIG_BPF_TOOLCHAIN_NONE=y" >> ".config"
		rm -f target/linux/generic/hack-7.4/999-mptcp-bpf-scheduler.patch
	fi
	echo 'CONFIG_EXTRA_OPTIMIZATION="-fno-caller-saves -fno-plt -Wno-stringop-truncation -Wno-stringop-overread -Wno-calloc-transposed-args -Wno-error=int-conversion"' >> ".config"
	# Remove for now packages that doesn't compile
	rm -rf package/kernel/rtl8812au-ct
	rm -rf package/kernel/r8101
	rm -rf package/utils/bcm27xx-utils
	echo 'CONFIG_PACKAGE_apk-openssl=y' >> ".config"
	if [ ! -d target/linux/`sed -nE 's/CONFIG_TARGET_([a-z0-9]*)=y/\1/p' ".config" | tr -d "\n"`/patches-7.4 ]; then
		echo "Sorry but kernel 7.4 is not supported on your arch yet"
		NOT_SUPPORTED="1"
	fi
fi

#rm -rf feeds/packages/libs/libwebp
cd "../../.."
rm -rf feeds/${OMR_KERNEL}/luci/modules/luci-mod-network

if [ -d feeds/${OMR_KERNEL}/${OMR_DIST}/luci-mod-status ]; then
	rm -rf feeds/${OMR_KERNEL}/luci/modules/luci-mod-status
elif [ "$OMR_KERNEL" = "6.18" ] || [ "$OMR_KERNEL" = "7.3" ] || [ "$OMR_KERNEL" = "7.4" ]; then
	cd feeds/${OMR_KERNEL}
	if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-syslog-wrapper.patch; then
		patch -N -p1 -s < ../../patches/luci-syslog-wrapper.patch
	fi
	cd -
else
	cd feeds/${OMR_KERNEL}
	if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-syslog.patch; then
		patch -N -p1 -s < ../../patches/luci-syslog.patch
	fi
	cd -
fi

#cd feeds/${OMR_KERNEL}
#if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-unbound-logread.patch; then
#	patch -N -p1 -s < ../../patches/luci-unbound-logread.patch
#fi
#cd -


[ -d feeds/${OMR_KERNEL}/${OMR_DIST}/luci-app-statistics ] && rm -rf feeds/${OMR_KERNEL}/luci/applications/luci-app-statistics
[ -d feeds/${OMR_KERNEL}/${OMR_DIST}/luci-proto-modemmanager ] && rm -rf feeds/${OMR_KERNEL}/luci/protocols/luci-proto-modemmanager
[ -d ${OMR_FEED}/libgpiod ] && rm -rf feeds/${OMR_KERNEL}/packages/libs/libgpiod
[ -d ${OMR_FEED}/iperf3 ] && rm -rf feeds/${OMR_KERNEL}/packages/net/iperf3
[ -d ${OMR_FEED}/golang ] && {
	rm -rf feeds/${OMR_KERNEL}/packages/lang/golang
	cp -r ${OMR_FEED}/golang feeds/${OMR_KERNEL}/packages/lang/
}
[ -d ${OMR_FEED}/openvpn ] && rm -rf feeds/${OMR_KERNEL}/packages/net/openvpn
[ -d ${OMR_FEED}/iproute2 ] && rm -rf feeds/${OMR_KERNEL}/packages/network/utils/iproute2
[ -d ${CUSTOM_FEED}/syslog-ng ] && rm -rf feeds/${OMR_KERNEL}/packages/admin/syslog-ng

echo "Add Occitan translation support"
cd feeds/${OMR_KERNEL}
if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-occitan.patch; then
	patch -N -p1 -s < ../../patches/luci-occitan.patch
	#sh feeds/luci/build/i18n-add-language.sh oc
fi
# openwrt/luci#8893: wifi-iface sections spanning several radios (MLO), used by
# the multi-radio wireless.js in the OMR luci-mod-network. Not on 6.6, whose
# older LuCI the patch doesn't fit: single-radio networks work without it
if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-wifi-multi-radio.patch >/dev/null 2>&1 && \
   patch -N -p1 -s --dry-run < ../../patches/luci-wifi-multi-radio.patch >/dev/null 2>&1; then
	patch -N -p1 -s < ../../patches/luci-wifi-multi-radio.patch
fi
#if [ -d luci/modules/luci-mod-status ]; then
#	if ! patch -Rf -N -p1 -s --dry-run < ../../patches/luci-nftables.patch; then
#		patch -N -p1 -s < ../../patches/luci-nftables.patch
#	fi
#fi

cd ../..
[ -d $OMR_FEED/luci-base/po/oc ] && cp -rf $OMR_FEED/luci-base/po/oc feeds/${OMR_KERNEL}/luci/modules/luci-base/po/
echo "Done"

cd "$OMR_TARGET/${OMR_KERNEL}/source"
echo "Update feeds index"
cp .config .config.keep
scripts/feeds clean
scripts/feeds update -a

#cd -
#echo "Checking if fullconenat-luci patch is set or not"
##if ! patch -Rf -N -p1 -s --dry-run < patches/fullconenat-luci.patch; then
#	echo "apply..."
#	patch -N -p1 -s < patches/fullconenat-luci.patch
#fi
#echo "Done"
#cd "$OMR_TARGET/${OMR_KERNEL}/source"

if [ "$OMR_ALL_PACKAGES" = "yes" ]; then
	scripts/feeds install -a -d m -p packages
	scripts/feeds install -a -d m -p luci
fi
if [ -n "$CUSTOM_FEED" ]; then
	scripts/feeds install -a -d m -p openmptcprouter
	scripts/feeds install -a -d y -f -p ${OMR_DIST}
else
	scripts/feeds install -a -d y -f -p openmptcprouter
fi
cp .config.keep .config
scripts/feeds install kmod-macremapper
echo "Done"

if [ ! -f "../../../$OMR_TARGET_CONFIG" ] || [ "$NOT_SUPPORTED" = "1" ]; then
	echo "Target $OMR_TARGET not found ! You have to configure and compile your kernel manually."
	exit 1
fi
[ "$ONLY_PREPARE" = "yes" ] && exit 0
echo "Building $OMR_DIST for the target $OMR_TARGET with kernel ${OMR_KERNEL}"
make defconfig
make IGNORE_ERRORS=m "$@"
echo "Done"
