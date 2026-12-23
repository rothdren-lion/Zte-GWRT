# GWRT for ZTE ZX279133

GWRT theme and package set on the ZTE target. This repository is based on
`fxfall/ZWRT`; upstream ImmortalWrt repositories are not modified.

## 261223-01 全机型配置（ZX279132 + ZX279133 一条线）

- `configs/config.zte-261223-01-all` 使用 `CONFIG_TARGET_ALL_PROFILES=y` +
  `CONFIG_TARGET_PER_DEVICE_ROOTFS=y`，自动选中 target `zte/zx279133` 下当前全部
  32 款 ZX279132 / ZX279133 机型；后续上游新增机型也会自动纳入，无需再维护设备列表。
- 含 BTF / XDP / honk、zmesh、GWRT 主题与 `luci-app-gwrt-hosts`。之前的
  big/nohonk 拆分不再必要：G7615 v1 已是 12 MiB Syzygy 内核槽，SR1010 U-Boot
  补丁已移除 8 MiB heap 限制。
- 重新生成：`VER=YYMMDD-NN MODE=all sh gwrt-mk-sg350h-config.sh`
- 注意：`IMAGES :=` 的内存版机型（FXM6000/SG651H/SG659HZ/G100S/G7611V2/SR7420）
  默认不产出 sysupgrade；如需 `initramfs.itb`，在配置中打开
  `CONFIG_TARGET_ROOTFS_INITRAMFS=y`。SR7420 的 sysupgrade 还需传入
  `SR7420_UBOOT_BIN` / `SR7420_HEADER_BIN`。

## 261203-04 test build

Two devices, full package set:

| Device | Image | Kernel | Rootfs |
| --- | --- | --- | --- |
| STAR SG350H | `gwrt-261203-04-zte-zx279133-star_sg350h-squashfs-sysupgrade.bin` | 9.53 MB | 50 MB |
| ZTE F7005MV3 | `gwrt-261203-04-zte-zx279133-zte_f7005mv3-squashfs-sysupgrade.bin` | 9.53 MB | 50 MB |

Only `squashfs-sysupgrade.bin` is produced. `CONFIG_TARGET_ROOTFS_INITRAMFS`
is disabled because the full initramfs does not fit the ZTE slots.

Packages include: GWRT theme r136, Bandix, honk, samba4, easytier LuCI
(core binary not bundled), tv-adblock, route-tool, PON info, gwrt-agent,
DDNS, coremark, and ZTE PON/NPU/SQM/IPTV. daed and OAF are not included;
ZTE already provides a hardware DPI path.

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

## open-app-filter note

OAF is intentionally not selected: the ZTE platform already provides a
hardware DPI/flow-classification path, and appfilter duplicates it. The
Linux 7.3 compatibility patch remains in `patches/` for reference only.

## Status

Built and checked structurally; **not flashed or tested on hardware**. This
build removes OAF, caps the CPU at 1.3 GHz, adds thermal trips, and reclaims
TX completions on every xmit to address the reported 90 Mbps host-to-LAN
limit. Verify LAN TX/RX, PON, NPU offload, SQM, thermal throttling, and
recovery before using these on a live ONT.
