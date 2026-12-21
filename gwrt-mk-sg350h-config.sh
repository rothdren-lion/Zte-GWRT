#!/bin/sh
# ---------------------------------------------------------------------------
# gwrt-mk-zte-config.sh (原 gwrt-mk-sg350h-config.sh)
# 生成 ZTE ZX279133 全机型 GWRT 固件配置
#
# 用法：
#   sh gwrt-mk-sg350h-config.sh
#   VER=261130-01 sh gwrt-mk-sg350h-config.sh
#   MODE=test sh gwrt-mk-sg350h-config.sh   # star_sg350h + zte_f7005mv3
#   MODE=all  sh gwrt-mk-sg350h-config.sh   # 全部 15 个机型（统一 GWRT 模板）
#
# 机型（target zte / zx279133，全部 15 个）：
#   star_sg350h, zte_f7005mv3, zte_g7615,
#   zte_zxslc-sr1010, zte_zxslc-sr1010-max,
#   zte_f7005tv3, zte_f7015tv3, zte_f7015uv3b, zte_f7615uv3b,
#   zte_g7615av5, zte_g7615v2, zte_g7715v5,
#   cmdc_hx5-9salite, skyworth_sk-d840n, skyworth_sk-d849n-cu
#
# 插件按 AN7581 光猫配置思路，另加本机要求的：
#   tv-adblock, easytier, route-tool, pon-info, honk,
#   samba4, gwrt-agent。mesh-led 不加入（各机型 LED 不同）。
# ---------------------------------------------------------------------------
set -e

TOP=$(cd "$(dirname "$0")" && pwd)
cd "$TOP"

# --- feed patch: per-port LuCI theme (native Bootstrap on 81/444) ----------
RUNTIME_UC="$TOP/feeds/luci/modules/luci-base/ucode/runtime.uc"
PORT_PATCH="$TOP/patches/luci-base-001-port-theme.patch"
if [ -f "$RUNTIME_UC" ] && ! grep -q "getenv('SERVER_PORT')" "$RUNTIME_UC"; then
	echo "==> 应用 LuCI 分端口主题补丁"
	patch -d "$TOP/feeds/luci" -p1 -N < "$PORT_PATCH"
fi

VER=${VER:-$(date +%y%m%d)-01}
MODE=${MODE:-full}
case "$MODE" in
full) DEF_DEVICES="star_sg350h zte_f7005mv3 zte_zxslc-sr1010-max" ;;
small) DEF_DEVICES="zte_g7615 zte_zxslc-sr1010" ;;
nohonk) DEF_DEVICES="zte_g7615 zte_zxslc-sr1010" ;;
test) DEF_DEVICES="star_sg350h zte_f7005mv3" ;;
all) DEF_DEVICES="star_sg350h zte_f7005mv3 zte_g7615 zte_zxslc-sr1010 zte_zxslc-sr1010-max cmdc_hx5-9salite skyworth_sk-d840n skyworth_sk-d849n-cu zte_f7005tv3 zte_f7015tv3 zte_f7015uv3b zte_f7615uv3b zte_g7615av5 zte_g7615v2 zte_g7715v5" ;;
*) echo "ERROR: MODE=$MODE (full|small|nohonk|test|all)" >&2; exit 1 ;;
esac
OUT=${OUT:-$TOP/configs/config.zte-$VER-$MODE}
BAK="$TOP/.config.bak-$(date +%Y%m%d-%H%M%S)"

SUB=${SUB:-zx279133}
DEVICES=${DEVICES:-$DEF_DEVICES}

echo "==> 模式: $MODE"
echo "==> 目标: zte / $SUB"
echo "==> 机型: $DEVICES"
echo "==> 输出: $OUT"

# --- 0. 备份现有 .config ----------------------------------------------------
if [ -f "$TOP/.config" ]; then
	cp "$TOP/.config" "$BAK"
	echo "==> 已备份现有 .config -> $BAK"
fi

mkdir -p "$TOP/configs"

# --- 1. 最小 seed config ----------------------------------------------------
cat >"$OUT" <<EOF
CONFIG_MODULES=y
CONFIG_HAVE_DOT_CONFIG=y
CONFIG_HOST_OS_LINUX=y
CONFIG_TARGET_zte=y
CONFIG_TARGET_zte_${SUB}=y
CONFIG_TARGET_MULTI_PROFILE=y
CONFIG_TARGET_PER_DEVICE_ROOTFS=y
CONFIG_IMAGEOPT=y
CONFIG_VERSIONOPT=y
CONFIG_VERSION_DIST="GWRT"
CONFIG_VERSION_MANUFACTURER="GWRT"
CONFIG_VERSION_NUMBER="$VER"
CONFIG_VERSION_CODE="r0-$VER"
CONFIG_VERSION_FILENAMES=y
CONFIG_LUCI_LANG_zh_Hans=y
CONFIG_PACKAGE_luci=y
EOF

for d in $DEVICES; do
	echo "CONFIG_TARGET_DEVICE_zte_${SUB}_DEVICE_${d}=y" >>"$OUT"
done

cp "$OUT" "$TOP/.config"

# --- 2. defconfig 展开出完整选项 -------------------------------------------
make defconfig >/dev/null

# --- 3. 追加选包 ------------------------------------------------------------
add_pkg() {
	sym=$1
	grep -q "^CONFIG_PACKAGE_${sym}=y$" "$TOP/.config" && return 0
	if grep -q "^# CONFIG_PACKAGE_${sym} is not set$" "$TOP/.config"; then
		sed -i "s|^# CONFIG_PACKAGE_${sym} is not set$|CONFIG_PACKAGE_${sym}=y|" "$TOP/.config"
	else
		# Hidden symbols are absent from .config; append and let defconfig keep it.
		echo "CONFIG_PACKAGE_${sym}=y" >>"$TOP/.config"
	fi
	echo "  + $sym"
}

add_pkg_m() {
	sym=$1
	# A prior =y leaves DEFAULT_* behind, which would promote it back to y.
	for d in "CONFIG_DEFAULT_${sym}" "CONFIG_MODULE_DEFAULT_${sym}"; do
		sed -i "s|^${d}=y$|# ${d} is not set|" "$TOP/.config"
	done
	grep -q "^CONFIG_PACKAGE_${sym}=m$" "$TOP/.config" && return 0
	if grep -q "^CONFIG_PACKAGE_${sym}=y$" "$TOP/.config"; then
		sed -i "s|^CONFIG_PACKAGE_${sym}=y$|CONFIG_PACKAGE_${sym}=m|" "$TOP/.config"
	elif grep -q "^# CONFIG_PACKAGE_${sym} is not set$" "$TOP/.config"; then
		sed -i "s|^# CONFIG_PACKAGE_${sym} is not set$|CONFIG_PACKAGE_${sym}=m|" "$TOP/.config"
	else
		echo "CONFIG_PACKAGE_${sym}=m" >>"$TOP/.config"
	fi
	echo "  =m $sym"
}

unset_pkg() {
	sym=$1
	grep -q "^CONFIG_PACKAGE_${sym}=y$" "$TOP/.config" || return 0
	sed -i "s|^CONFIG_PACKAGE_${sym}=y$|# CONFIG_PACKAGE_${sym} is not set|" "$TOP/.config"
	echo "  - $sym"
}

# 通用 CONFIG_* 开关（内核选项等）
set_opt() {
	sym=$1
	grep -q "^${sym}=y$" "$TOP/.config" && return 0
	if grep -q "^# ${sym} is not set$" "$TOP/.config"; then
		sed -i "s|^# ${sym} is not set$|${sym}=y|" "$TOP/.config"
	else
		echo "${sym}=y" >>"$TOP/.config"
	fi
	echo "  * ${sym}=y"
}

unset_opt() {
	sym=$1
	grep -q "^# ${sym} is not set$" "$TOP/.config" && return 0
	sed -i "s|^${sym}=y$|# ${sym} is not set|" "$TOP/.config"
	echo "  * # ${sym} is not set"
}

echo "[zte] GWRT 主题与依赖:"
for p in \
	luci-theme-gwrt \
	luci-app-gwrt-hosts \
	gwrt-wifi-defaults ; do
	add_pkg "$p"
done

echo "[zte] 主题流量卡数据源:"
for p in \
	bandix-plus \
	luci-app-bandix-plus \
	luci-i18n-bandix-plus-zh-cn ; do
	add_pkg "$p"
done

echo "[zte] ZTE PON / NPU / SQM 套件:"
for p in \
	kmod-zte-direct-ge \
	luci-app-zte-pon \
	luci-i18n-zte-pon-zh-cn \
	luci-app-zte-sqm \
	luci-i18n-zte-sqm-zh-cn \
	luci-app-zte-iptv \
	luci-i18n-zte-iptv-zh-cn ; do
	add_pkg "$p"
done

echo "[zte] ZTE Mesh (1905.1 / EasyMesh / FTTR 控制器):"
for p in \
	zte-meshd \
	luci-app-zte-mesh ; do
	add_pkg "$p"
done

echo "[zte] GWRT 广告拦截与 agent:"
for p in \
	gwrt-tv-adblock \
	luci-app-gwrt-tvadblock \
	gwrt-agent ; do
	add_pkg "$p"
done

echo "[zte] EasyTier:"
for p in \
	luci-app-easytier \
	luci-i18n-easytier-zh-cn ; do
	add_pkg "$p"
done

echo "[zte] 代理:"
for p in \
	luci-app-prism ; do
	add_pkg "$p"
done

echo "[zte] DDNS:"
for p in \
	ddns-scripts \
	luci-app-ddns \
	luci-i18n-ddns-zh-cn \
	ddns-scripts-cloudflare \
	ddns-scripts-dnspod-v3 \
	ddns-scripts-aliyun ; do
	add_pkg "$p"
done

echo "[zte] 网络/分区测试工具:"
for p in \
	iperf3 \
	libiperf3 \
	sgdisk \
	fdisk \
	sfdisk ; do
	add_pkg "$p"
done

echo "[zte] 工具 / PON 信息:"
for p in \
	luci-app-route-tool \
	luci-app-pon-info ; do
	add_pkg "$p"
done

echo "[zte] OAF: 已移除（ZTE 硬件 DPI 重复）"

case "$MODE" in small|nohonk) ;; *)
echo "[zte] honk:"
for p in \
	honk \
	luci-app-honk \
	luci-lib-daeuniverse \
	vmlinux-btf-builtin ; do
	add_pkg "$p"
done
;; esac

if [ "$MODE" != small ]; then
echo "[zte] Samba4 与文件系统:"
for p in \
	samba4-server \
	luci-app-samba4 \
	luci-i18n-samba4-zh-cn \
	kmod-fs-ext4 \
	kmod-fs-exfat \
	kmod-fs-vfat \
	kmod-fs-ntfs3 \
	kmod-nls-utf8 \
	e2fsprogs \
	automount ; do
	add_pkg "$p"
done
fi

echo "[zte] 预留内核模块（不安装，仅编译为 =m）:"
for p in \
	kmod-wireguard \
	wireguard-tools \
	luci-proto-wireguard \
	kmod-veth \
	kmod-br-netfilter \
	kmod-nf-ipvs \
	kmod-ipt-physdev \
	kmod-dummy \
	kmod-ipt-ipset \
	kmod-ipt-conntrack \
	kmod-ipt-nat \
	kmod-ipt-nat6 \
	kmod-ipt-extra \
	kmod-nf-nat \
	kmod-macvlan \
	kmod-vxlan ; do
	add_pkg_m "$p"
done

echo "[zte] 基础增强:"
for p in \
	dnsmasq-full \
	firewall4 \
	ip-full \
	kmod-zram \
	zram-swap \
	block-mount \
	usbutils \
	coremark \
	luci-app-package-manager \
	luci-i18n-package-manager-zh-cn ; do
	add_pkg "$p"
done

unset_opt CONFIG_TARGET_ROOTFS_INITRAMFS

if [ "$MODE" != small ] && [ "$MODE" != nohonk ]; then
echo "[zte] 内核 BPF/BTF（honk 需要）:"
set_opt CONFIG_KERNEL_DEBUG_INFO
unset_opt CONFIG_KERNEL_DEBUG_INFO_REDUCED
set_opt CONFIG_KERNEL_DEBUG_INFO_BTF
set_opt CONFIG_KERNEL_BPF_EVENTS
set_opt CONFIG_KERNEL_XDP_SOCKETS
else
echo "[zte] 精简内核（无 BTF，适配 8M/41M 槽）:"
unset_opt CONFIG_KERNEL_DEBUG_INFO
unset_opt CONFIG_KERNEL_DEBUG_INFO_BTF
unset_opt CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES
unset_opt CONFIG_KERNEL_BPF_EVENTS
unset_opt CONFIG_KERNEL_XDP_SOCKETS
fi

echo "[zte] 清除（体积/无关重包/冲突包）:"
for p in \
	dnsmasq \
	firewall \
	ip-tiny \
	openclash \
	luci-app-openclash \
	gecoosac \
	luci-app-gecoosac \
	docker \
	dockerd \
	podman \
	luci-app-podman-market \
	easytier \
	daed \
	daed-geoip \
	daed-geosite \
	luci-app-daed \
	luci-i18n-daed-zh-cn \
	luci-app-ttyd \
	ttyd ; do
	unset_pkg "$p"
done
# OAF 已彻底移除：ZTE 硬件自带 DPI/流分类，OAF 重复且引入不存在的 kmod-oaf/appfilter
# （2026-12-10：原先在这里 unset appfilter/kmod-oaf/luci-app-oaf/luci-i18n-oaf-zh-cn，
#   但这几个包本仓/feed 都不存在，unset 不存在的包无意义，改为不再引用。）

# --- 4. 再次 defconfig，并确认关键选项没有被丢弃 ----------------------------
make defconfig >/dev/null

need_pkg() {
	sym=$1
	grep -q "^CONFIG_PACKAGE_${sym}=y$" "$TOP/.config" || {
		echo "ERROR: 选项被丢弃: CONFIG_PACKAGE_${sym}" >&2
		exit 1
	}
}
need_opt() {
	sym=$1
	if grep -q "^# ${sym} is not set$" "$TOP/.config"; then
		echo "ERROR: 选项未生效: ${sym}" >&2
		exit 1
	fi
}

for p in \
	luci-theme-gwrt luci-app-gwrt-hosts bandix-plus gwrt-agent gwrt-tv-adblock \
	luci-app-easytier luci-app-route-tool luci-app-pon-info luci-app-ddns ddns-scripts \
	coremark \
	dnsmasq-full firewall4 ip-full ; do
	need_pkg "$p"
done
case "$MODE" in small|nohonk) ;; *)
	for p in honk luci-app-honk; do
		need_pkg "$p"
	done
	need_opt CONFIG_KERNEL_DEBUG_INFO_BTF
;; esac
if [ "$MODE" != small ]; then
	for p in samba4-server luci-app-samba4; do
		need_pkg "$p"
	done
fi

cp "$TOP/.config" "$OUT"

echo
echo "==> 完成: $OUT"
echo "==> 设备: $(grep -c '^CONFIG_TARGET_DEVICE_zte_.*=y$' "$OUT") 个"
echo "==> 设备列表:"
grep '^CONFIG_TARGET_DEVICE_zte_.*=y$' "$OUT" | sed 's/^/    /'
echo "==> PON:  $(grep -E '^CONFIG_PACKAGE_(kmod-zte|zte-pon|luci-app-zte)' "$OUT" | tr '\n' ' ')"
echo "==> 主题: $(grep -E '^CONFIG_PACKAGE_(luci-theme-gwrt|gwrt-wifi-defaults|bandix-plus|luci-app-bandix-plus)' "$OUT" | tr '\n' ' ')"
echo "==> 体积预算检查（下面应为空）:"
grep -E '^CONFIG_PACKAGE_(openclash|docker|podman|gecoosac)=y$' "$OUT" || echo "  重包均已排除"
