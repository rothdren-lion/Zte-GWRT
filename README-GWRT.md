# GWRT for ZTE ZX279133 / SG350H

This branch adds the GWRT LuCI theme and a GWRT-style package set on top of the
ZTE ZX279133 target. It does not modify the upstream ImmortalWrt repositories;
everything is built from this repository.

## Images

Version: `261130-01` (GWRT). Five sysupgrade images are produced in two passes
because the hardware slots differ:

| Device | Image | Mode | Kernel size | Rootfs |
| --- | --- | --- | --- | --- |
| STAR SG350H | `...-star_sg350h-squashfs-sysupgrade.bin` | full | 9.5 MB | 80 MB |
| ZTE F7005MV3 | `...-zte_f7005mv3-squashfs-sysupgrade.bin` | full | 9.5 MB | 80 MB |
| ZTE SR1010 Max | `...-zte_zxslc-sr1010-max-squashfs-sysupgrade.bin` | full | 8.5 MB | 79 MB |
| ZTE G7615 | `...-zte_g7615-squashfs-sysupgrade.bin` | small | 8.06 MB | 40 MB |
| ZTE SR1010 | `...-zte_zxslc-sr1010-squashfs-sysupgrade.bin` | small | — (custom) | 39 MB |

`full` contains: GWRT theme r128 + Bandix, daed, honk, samba4, easytier,
OAF/appfilter, tv-adblock, route-tool, PON info, gwrt-agent, ZTE PON/NPU/SQM/IPTV.

`small` omits daed/honk/samba4 (and BTF/debug kernel) because G7615 has an
8 MiB kernel slot and the standard SR1010 has a 41 MiB total slot. It still
contains the GWRT theme, Bandix, easytier, OAF, tv-adblock, route-tool,
PON info, gwrt-agent and ZTE PON/SQM/IPTV.

## Build

Feeds and host tools must be prepared first (proxy variables must be unset in
this environment; the configured 127.0.0.1:7890 proxy is not reachable):

```sh
cd /home/godsun/build/zte-gwrt-inspect
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
  ./scripts/feeds update -a && ./scripts/feeds install -a
```

Full pass (STAR / F7005MV3 / SR1010 Max):

```sh
MODE=full VER=261130-01 sh gwrt-mk-sg350h-config.sh
make -j8 download
make -j8 world
```

Small pass (G7615 / SR1010):

```sh
MODE=small VER=261130-01 sh gwrt-mk-sg350h-config.sh
# switch the kernel/rootfs to the small config before rebuilding:
rm -rf build_dir/target-aarch64_cortex-a53_musl/root.orig-zte \
       build_dir/target-aarch64_cortex-a53_musl/root-zte \
       staging_dir/target-aarch64_cortex-a53_musl/root-zte
make package/install target/install -j4
```

`CONFIG_TARGET_ROOTFS_INITRAMFS` is deliberately disabled: the full initramfs
does not fit the ZTE slots. Only sysupgrade images are produced.

## open-app-filter on Linux 7.3

The feed version (`2025.07.03~a9e4637b`) does not build on Linux 7.3. After
`make package/feeds/packages/open-app-filter/prepare`, apply:

```sh
sh scripts/apply-oaf-linux73-patch.sh
```

The patch replaces removed APIs (`del_timer_sync`, `from_timer`, `strncpy`,
missing `netfilter_ipv4.h`). It is required before compiling `kmod-oaf`.

## Additional local changes

- `package/kernel/linux/modules/netsupport.mk`: removed `@!TARGET_zte` from the
  generic `kmod-tun` package so ZTE's `kmod-npu-tun` provider does not create a
  Kconfig recursive dependency. ZTE still selects `kmod-npu-tun`.
- `package/luci-app-easytier/*/Makefile`: select `kmod-npu-tun` on ZTE instead
  of the generic `kmod-tun`.
- `target/linux/zte/zx279133/config-7.3`: enable
  `CONFIG_ZTE_ZX279133_LAN_CONDUIT=m` and `CONFIG_ZTE_ZX279133_RTL8372N=m`
  so the SR1010 switch modules are actually built.
- `gwrt-mk-sg350h-config.sh`: `MODE=full|small`, GWRT dist name/version,
  five-device selection split by slot budget.

## Status

The images were built and their manifests checked, but they have **not** been
flashed or tested on hardware. Test PON/GE/NPU, the GWRT theme, Bandix traffic,
daed/honk OAF runtime, and recovery before using them on a live ONT.
