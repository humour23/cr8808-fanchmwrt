#!/usr/bin/env bash
# 编译主脚本：带时间预算 + 已知坑自修复重试 + 失败阶段详细重跑
set -uo pipefail

SRC="${SRC:?SRC 未设置}"
JOBS="${JOBS:-4}"
BUDGET_MIN="${BUDGET_MIN:-300}"
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WS="${GITHUB_WORKSPACE:-$KIT}"
LOG="$WS/build.log"
touch "$LOG"
cd "$SRC"

deadline=$(( $(date +%s) + BUDGET_MIN * 60 ))
log() { printf '\n==== [%s] %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$LOG"; }
remain() { echo $(( deadline - $(date +%s) )); }

fix_obstack() {
	local f d
	f=$(find build_dir -path '*elfutils*/libgnu/obstack.h' -print -quit 2>/dev/null)
	[ -n "${f:-}" ] || return 1
	d=$(dirname "$f")
	log "修补 elfutils obstack: $d"
	if ! grep -q 'SMALL_PTRDIFF_T *=' "$d/Makefile" 2>/dev/null; then
		sed -i '/^REPLACE_OBSTACK *=/a SMALL_PTRDIFF_T = 0' "$d/Makefile"
	fi
	sed -e 's|@SMALL_PTRDIFF_T@|0|g' -e 's|@REPLACE_OBSTACK@|1|g' "$d/obstack.in.h" >"$f"
	rm -f "$d"/libgnu_la-obstack.o "$d"/libgnu_la-obstack.lo 2>/dev/null
	return 0
}

fix_init_name() {
	local pkg="$SRC/package/fcm/fullconenat" f
	f=$(find "$pkg" -name 'libipt_FULLCONENAT.c' -print -quit 2>/dev/null)
	[ -n "${f:-}" ] || return 1
	grep -q 'void _init(void)' "$f" || return 1
	log "修补 fullconenat 的 _init 符号冲突: $f"
	sed -i 's/^void _init(void)/#ifndef _INIT\n# define _INIT libipt_FULLCONENAT_init\n#endif\n\nvoid _INIT(void)/' "$f"
	return 0
}

fix_subdirs() {
	local hits
	mapfile -t hits < <(grep -rl 'SUBDIRS="\$(PKG_BUILD_DIR)"' package feeds 2>/dev/null || true)
	[ "${#hits[@]}" -gt 0 ] || return 1
	log "修补 SUBDIRS= -> M= （${#hits[@]} 处）"
	sed -i 's|SUBDIRS="$(PKG_BUILD_DIR)"|M="$(PKG_BUILD_DIR)"|g' "${hits[@]}"
	return 0
}

dump_summary() {
	[ -n "${GITHUB_STEP_SUMMARY:-}" ] || return 0
	{
		echo "## 编译失败摘要"
		echo
		echo '```'
		tail -n 120 "$LOG" 2>/dev/null | cut -c1-300
		echo '```'
		echo
		echo "### 错误行"
		echo '```'
		grep -n -iE "error:|Error [0-9]+|ERROR:|failed|undefined reference" "$LOG" 2>/dev/null | tail -n 60 | cut -c1-300
		echo '```'
	} >>"$GITHUB_STEP_SUMMARY"
}

# 失败后自动用详细模式重跑失败阶段，把真正的报错抓进日志
verbose_retry() {
	local tgt
	tgt=$(grep -oE 'ERROR: [A-Za-z0-9_./-]+ failed to build' "$LOG" 2>/dev/null | tail -1 | awk '{print $2}')
	case "$tgt" in
		target/linux|target) tgt="target/linux" ;;
		package) tgt="package" ;;
		"") tgt="target/linux" ;;
	esac
	log "详细模式重跑失败阶段：make -j1 V=s $tgt/install"
	timeout 900 make -j1 V=s "$tgt/install" 2>&1 | tee -a "$LOG" | tail -100
	log "详细重跑结束"
}

attempt=0
while :; do
	attempt=$((attempt + 1))
	rem=$(remain)
	if [ "$rem" -lt 900 ]; then
		log "剩余 $((rem / 60)) 分钟，不再开新一轮编译"
		break
	fi
	log "第 $attempt 轮：make -j$JOBS world（预算 $((rem / 60)) 分钟）"
	timeout -k 60 "$((rem - 60))" make -j"$JOBS" world 2>&1 | tee -a "$LOG"
	rc=${PIPESTATUS[0]}
	log "第 $attempt 轮结束 rc=$rc"
	[ "$rc" -eq 0 ] && { log "编译成功"; break; }
	if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
		log "触到时间上限，本次先收尾"; break
	fi
	if [ "$attempt" -lt 3 ] && grep -q '#if with no expression' "$LOG" && fix_obstack; then continue; fi
	if [ "$attempt" -lt 3 ] && grep -q 'multiple definition of' "$LOG" && grep -q '_init' "$LOG" && fix_init_name; then continue; fi
	if [ "$attempt" -lt 3 ] && grep -q 'ERROR: module' "$LOG" && fix_subdirs; then continue; fi
	log "未识别的失败，保留日志退出"
	break
done

sudo pkill -f 'make -j' 2>/dev/null || true

if ! compgen -G "bin/targets/qualcommax/ipq50xx/*redmi_ax3000*squashfs-nand-factory.ubi" >/dev/null; then
	verbose_retry || true
fi

log "=== 产物检查 ==="
ls -l bin/targets/qualcommax/ipq50xx/ 2>/dev/null | tail -40 || true
if compgen -G "bin/targets/qualcommax/ipq50xx/*redmi_ax3000*squashfs-nand-factory.ubi" >/dev/null; then
	log "已产出 factory.ubi（原厂 U-Boot TFTP 刷机用）"
else
	log "未产出 factory.ubi（本次 run 失败或未跑完）"
	dump_summary
	exit 1
fi
