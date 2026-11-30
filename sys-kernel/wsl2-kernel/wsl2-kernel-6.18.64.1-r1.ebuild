# Copyright 2020-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit phx-kernel-build

MY_P="linux-${PV%.*}"

DESCRIPTION="Linux kernel built with Microsoft's WSL patches and defaults"
HOMEPAGE="
	https://github.com/microsoft/WSL2-Linux-Kernel/
	https://www.kernel.org/
"
#S=${WORKDIR}/${MY_P}

LICENSE="GPL-2"
if [[ "$(ver_cut 3)" == "9999" ]]; then
	EGIT_REPO_URI="https://github.com/microsoft/WSL2-Linux-Kernel"
	EGIT_BRANCH="linux-msft-wsl-$(ver_cut 1-2).y"
	inherit git-r3
else
	SRC_URI="https://github.com/microsoft/WSL2-Linux-Kernel/archive/refs/tags/linux-msft-wsl-${PV}.tar.gz"
	KEYWORDS="~amd64 ~arm64"
	S="${WORKDIR}/WSL2-Linux-Kernel-linux-msft-wsl-${PV}"
fi
#PDEPEND="
#	>=virtual/dist-kernel-${PV}
#"
IUSE="debug"
# qemu-img and mke2fs are used while packing modules.vhdx
BDEPEND="
	app-emulation/qemu
	sys-fs/e2fsprogs
"
src_prepare() {
	default
	# tools/lib/perf and tools/lib/bpf append -Werror unconditionally.
	sed -i -e 's@-Werror@@' \
		tools/lib/perf/Makefile tools/lib/bpf/Makefile || die
	case ${ARCH} in
		arm | hppa | loong | sparc | x86)
			> .config || die
			;;
		amd64)
			cp "${S}/Microsoft/config-wsl" .config || die
			;;
		arm64)
			cp "${S}/Microsoft/config-wsl-arm64" .config || die
			;;
		*)
			die "Unsupported Arch ${ARCH}"
			;;
		esac
	phx-kernel-build_merge_configs
}
src_compile() {
	phx-kernel-build_src_compile

	# phx-kernel-build compiles out of tree in ${WORKDIR}/build.
	emake O="${WORKDIR}/build" "${MAKEARGS[@]}" ARCH="$(tc-arch-kernel)" \
		INSTALL_MOD_PATH="${PWD}/modules" modules_install
	emake O="${WORKDIR}/build" "${MAKEARGS[@]}" ARCH="$(tc-arch-kernel)" \
		INSTALL_HDR_PATH="${PWD}/headers" headers_install
	emake -C tools/perf ARCH="$(tc-arch-kernel)" \
		NO_JEVENTS=1 NO_JVMTI=1 NO_LIBTRACEEVENT=1 WERROR=0 \
		install DESTDIR="${PWD}/perf" prefix=/
	local kver
	kver=$(emake -s O="${WORKDIR}/build" "${MAKEARGS[@]}" ARCH="$(tc-arch-kernel)" kernelrelease) || die
	"${S}/Microsoft/scripts/gen_artifacts_vhdx.sh" \
		"${PWD}/modules" "${PWD}/headers" "${PWD}/perf" \
		"${kver}" "${WORKDIR}/modules.vhdx" || die

}
pkg_postinst(){
	einfo "To use it with wsl, copy the kernel and modules VHDX to a windows drive"
	einfo "The modules VHDX is installed at /usr/share/${P}/modules.vhdx"
	einfo "Then configure C:\Users\<UserName>\.wslconfig"
	einfo "[wsl2]"
	einfo "kernel=..."
	einfo "kernelModules=...(path to vhd)"
	einfo "An example script was installed into /etc/kernel/postinst.d"
}
src_install(){
	dobin Microsoft/scripts/gen_artifacts_vhdx.sh
	phx-kernel-build_src_install
	insinto /etc/kernel/postinst.d
	newins "${FILESDIR}/gen-module-vhdx.sh" gen-module-vhdx.sh.example
	insinto "/usr/share/${P}"
	doins "${WORKDIR}/modules.vhdx"
}
