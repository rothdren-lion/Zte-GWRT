#!/bin/sh
# ---------------------------------------------------------------------------
# gwrt-mk-sg350h-config.sh — 生成 STAR SG350H (ZTE ZX279133) 的 GWRT 固件配置
#
# 用法：
#   sh gwrt-mk-sg350h-config.sh
#   VER=261129-01 sh gwrt-mk-sg350h-config.sh
#
# 目标：star_sg350h（XG-PON/GPON/EPON 光猫，ZX279133 双核 A53，512 MiB）
#
# 【配置来源】
#   参照 gwrt-mk-an7581-config.sh（AN7581 光猫）的插件思路，换成 ZTE 目标：
#   - 保留 ZTE 官方 PON / NPU / SQM / IPTV 套件（由 target/linux/zte 的
#     DEVICE_PACKAGES 与 target 配置自动带入，不在这里重复选）；
#   - 加入 GWRT 主题及其运行依赖（gwrt-wifi-defaults / wifi-scripts）；
#   - 加入主题流量卡所需的 bandix-plus（首页双栈流量唯一取样源）；
#   - 加入 zram、dnsmasq-full、包管理界面等基础增强。
#
# 【体积预算】
#   SG350H 为 32 MiB kernel 槽 + 211 MiB 共享 UBI，空间充足；本脚本不引入
#   openclash / docker / podman / 大型代理等重包。
#
# 【不覆盖其它编译】
#   只备份并重写本树 .config，不改 feeds、不改 target、不改其它 profile。
# ---------------------------------------------------------------------------
set -e

TOP=$(cd "$(dirname "$0")" && pwd)
cd "$TOP"

VER=${VER:-$(date +%y%m%d)-01}
OUT=${OUT:-$TOP/configs/config.sg350h-$VER}
BAK="$TOP/.config.bak-$(date +%Y%m%d-%H%M%S)"

DEVICE=${DEVICE:-star_sg350h}
SUB=${SUB:-zx279133}

echo "==> 目标: zte / $SUB / $DEVICE"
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
CONFIG_TARGET_DEVICE_zte_${SUB}_DEVICE_${DEVICE}=y
CONFIG_IMAGEOPT=y
CONFIG_VERSIONOPT=y
CONFIG_VERSION_DIST="ImmortalWrt"
CONFIG_VERSION_NUMBER="$VER"
CONFIG_VERSION_CODE="r0-$(git rev-parse --short HEAD 2>/dev/null || echo gwrt)"
CONFIG_VERSION_FILENAMES=y
CONFIG_LUCI_LANG_zh_Hans=y
CONFIG_PACKAGE_luci=y
EOF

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

unset_pkg() {
	sym=$1
	grep -q "^CONFIG_PACKAGE_${sym}=y$" "$TOP/.config" || return 0
	sed -i "s|^CONFIG_PACKAGE_${sym}=y$|# CONFIG_PACKAGE_${sym} is not set|" "$TOP/.config"
	echo "  - $sym"
}

echo "[sg350h] GWRT 主题与依赖:"
for p in \
	luci-theme-gwrt \
	gwrt-wifi-defaults ; do
	add_pkg "$p"
done

echo "[sg350h] 主题流量卡数据源:"
for p in \
	bandix-plus \
	luci-app-bandix-plus \
	luci-i18n-bandix-plus-zh-cn ; do
	add_pkg "$p"
done

echo "[sg350h] ZTE 光猫插件（部分已随 DEVICE_PACKAGES 带入）:"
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

echo "[sg350h] 基础增强:"
for p in \
	dnsmasq-full \
	firewall4 \
	ip-full \
	kmod-zram \
	zram-swap \
	block-mount \
	usbutils \
	luci-app-package-manager \
	luci-i18n-package-manager-zh-cn ; do
	add_pkg "$p"
done

echo "[sg350h] 清除（体积/无关重包）:"
for p in \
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
	coremark \
	luci-app-ttyd \
	ttyd ; do
	unset_pkg "$p"
done

# --- 4. 再次 defconfig 并保存 ------------------------------------------------
make defconfig >/dev/null
cp "$TOP/.config" "$OUT"

echo
echo "==> 完成: $OUT"
echo "==> 设备: $(grep -c '^CONFIG_TARGET_DEVICE_zte_.*=y$' "$OUT") 个"
echo "==> PON:  $(grep -E '^CONFIG_PACKAGE_(kmod-zte|zte-pon|luci-app-zte)' "$OUT" | tr '\n' ' ')"
echo "==> 主题: $(grep -E '^CONFIG_PACKAGE_(luci-theme-gwrt|gwrt-wifi-defaults|bandix-plus|luci-app-bandix-plus)' "$OUT" | tr '\n' ' ')"
echo "==> 体积预算检查（下面应为空）:"
grep -E '^CONFIG_PACKAGE_(openclash|docker|podman|gecoosac)=y$' "$OUT" || echo "  重包均已排除"
