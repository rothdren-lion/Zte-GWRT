# GWRT for ZTE ZX279133

GWRT theme and package set on the ZTE target. This repository is based on
`fxfall/ZWRT`; upstream ImmortalWrt repositories are not modified.

## 261202-01 test build

Two devices, full package set:

| Device | Image | Kernel | Rootfs |
| --- | --- | --- | --- |
| STAR SG350H | `gwrt-261202-01-zte-zx279133-star_sg350h-squashfs-sysupgrade.bin` | 9.53 MB | 54 MB |
| ZTE F7005MV3 | `gwrt-261202-01-zte-zx279133-zte_f7005mv3-squashfs-sysupgrade.bin` | 9.53 MB | 54 MB |

Only `squashfs-sysupgrade.bin` is produced. `CONFIG_TARGET_ROOTFS_INITRAMFS`
is disabled because the full initramfs does not fit the ZTE slots.

Packages include: GWRT theme r128, Bandix, honk, samba4, easytier LuCI
(core binary not bundled), OAF/appfilter, tv-adblock, route-tool, PON info,
gwrt-agent, DDNS, and ZTE PON/NPU/SQM/IPTV. daed is not included.

## Source base

- Upstream driver source: `fxfall/ZWRT` `889752e` (2026-12-02), kernel 7.3.7,
  including NPU/SQM, PON, RTL8221B, D-13 v2, SG350H LED/USB fixes.
- GWRT packages/theme: `rothdren-lion/gwrt-immortalwrt` `3f74a34` (2026-12-02).
- Image and slot definitions are kept local; upstream image changes were not
  merged. `target/linux/zte/image/*` is unchanged except for the local
  two-device selection.
- `target/linux/zte/zx279133/config-7.3` enables
  `CONFIG_ZTE_ZX279133_LAN_CONDUIT=m` and `CONFIG_ZTE_ZX279133_RTL8372N=m`
  so the SR1010 switch modules are built.
- `package/kernel/linux/modules/netsupport.mk` removes `@!TARGET_zte` from the
  generic `kmod-tun` package to avoid the Kconfig provider recursion.
- `package/luci-app-easytier/*/Makefile` selects `kmod-npu-tun` on ZTE.
- WireGuard/Docker/Podman kernel interfaces are built as `=m` where not
  required by installed features. `kmod-wireguard`, `kmod-vxlan` and
  `kmod-veth` stay `=y` because fnoffload/honk select them.

## Build

Feeds must be installed first. Unset the local proxy variables; the configured
`127.0.0.1:7890` proxy is not reachable.

```sh
cd /home/godsun/build/zte-gwrt-inspect
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
  ./scripts/feeds update -a && ./scripts/feeds install -a

MODE=test VER=261202-01 sh gwrt-mk-sg350h-config.sh
make -j8 download
make -j8 world
```

`MODE=test` selects STAR SG350H and F7005MV3 and includes honk but not daed.
`MODE=full` selects the three large-slot devices; `MODE=small` selects the
two constrained devices without honk/samba4.

## open-app-filter on Linux 7.3

After `make package/feeds/packages/open-app-filter/prepare`, apply:

```sh
sh scripts/apply-oaf-linux73-patch.sh
```

The patch replaces removed APIs (`del_timer_sync`, `from_timer`, `strncpy`)
and adds the missing `netfilter_ipv4.h` include.

## Status

Built and checked structurally; **not flashed or tested on hardware**. Verify
PON link, GE/LAN, NPU offload, SQM, the GWRT dashboard, and recovery before
using these on a live ONT.
