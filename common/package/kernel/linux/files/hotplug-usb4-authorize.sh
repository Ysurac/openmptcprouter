#!/bin/sh
# No boltd on OpenWrt: approve each new Thunderbolt device, else the
# controller keeps its PCIe tunnel down (security level "user"/"secure").
# Only when the IOMMU walls off the device's DMA, else plugging a device
# would hand it the router's memory.

[ "$ACTION" = add ] || exit 0
[ "$(cat "/sys$DEVPATH/authorized" 2>/dev/null)" = 0 ] || exit 0
domain=${DEVPATH#*/domain}
domain=domain${domain%%/*}
[ "$(cat "/sys/bus/thunderbolt/devices/$domain/iommu_dma_protection" 2>/dev/null)" = 1 ] || {
	logger -t thunderbolt "not authorizing ${DEVPATH##*/}: no IOMMU DMA protection on $domain"
	exit 0
}
echo 1 > "/sys$DEVPATH/authorized" && logger -t thunderbolt "authorized ${DEVPATH##*/}"
