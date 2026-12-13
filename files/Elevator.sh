#!/bin/sh
export QT_QPA_PLATFORM=xcb
export QT_PLUGIN_PATH=/opt/apps/com.alibabainc.dingtalk/files/9.0.0-Release.261201001
cd /opt/apps/com.alibabainc.dingtalk/files/9.0.0-Release.261201001
preload_libs=""   # Arch: system Mesa provides libgbm; the bundled copy was removed

# ===== launcher log (added for Arch) =====
DT_LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dingtalk-launcher"
mkdir -p "$DT_LOG_DIR" 2>/dev/null || { DT_LOG_DIR=/tmp/dingtalk-launcher; mkdir -p "$DT_LOG_DIR"; }
DT_LOG_FILE="$DT_LOG_DIR/launch-$(date +%Y%m%d-%H%M%S)-$$.log"
# keep only the 10 newest launch logs
ls -1t "$DT_LOG_DIR"/launch-*.log 2>/dev/null | tail -n +11 | while IFS= read -r old; do rm -f "$old"; done
# =========================================

# check os_info
os_name=`cat /etc/os-release | grep ^ID= | cut -d'=' -f 2`
echo ${os_name}

# check architecture
os_machine=`uname -m`

# Kylin systems with LG100 can abort on duplicate Mesa LLVM options.
if [ "$os_machine" = "loongarch64" ] &&
   grep -qxE "ID=(kylin|\"kylin\"|'kylin')" /etc/os-release &&
   [ -z "${LIBGL_ALWAYS_SOFTWARE+x}${GALLIUM_DRIVER+x}" ]; then
    for pci_device in /sys/bus/pci/devices/*; do
        [ -r "$pci_device/vendor" ] && [ -r "$pci_device/device" ] || continue
        IFS= read -r pci_vendor < "$pci_device/vendor" || continue
        IFS= read -r pci_product < "$pci_device/device" || continue
        if [ "$pci_vendor" = "0x0014" ] && [ "$pci_product" = "0x7a25" ]; then
            export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=softpipe
            break
        fi
    done
fi

libc_version=`getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}'`
libc_version_num=`echo "${libc_version}" | tr '.' ' '`
libc_version_m=0
libc_version_b=0
libc_lower=false
libc_lower_29=false # for cef109

for ia in ${libc_version_num}; do
  if [ ${libc_version_m} -eq 0 ]; then
   libc_version_m=$ia
  elif [ ${libc_version_b} -eq 0 ]; then
   libc_version_b=$ia
  fi
done

if [ ${libc_version_m} -lt 2 ]; then
    libc_lower=true
    libc_lower_29=true
fi
if [ ${libc_version_b} -lt 28 ]; then
    libc_lower=true
fi
if [ ${libc_version_b} -lt 29 ]; then
    libc_lower_29=true
fi
if [ ${libc_version_m} -gt 2 ]; then
    libc_lower=false
    libc_lower_29=false
fi

if [ "${os_name}" = "kylin" ]; then
    echo kylin branch
    if [ "${libc_lower}" = "true" ]; then 
        echo kylin v10 branch       
        preload_libs="./envlib.so ./libharfbuzz.so.0.20301.0 ./libgbm.so ./libidn2.so.0 ./libunistring.so.2 ./libz.so.1 "
    fi
    if [ "$os_machine" = "loongarch64" ] || [ "$os_machine" = "mips64" ]; then
        echo loongarch64 branch
        preload_libs="${preload_libs} ./libffi.so.6.0.4 "
    fi
    os_ver=`cat /etc/os-release | grep juniper`
    if [ ! -z "${os_ver}" ]; then
        echo ${os_ver}
        preload_libs="${preload_libs} ./libstdc++.so.6 "
    fi
else
    echo ${os_name} branch
    if [ "${libc_lower}" = "true" ]; then
        echo ${os_name} glibc lower branch 
        preload_libs="./envlib.so "
    fi
fi

is_enable_cef109=true
if [ "${is_enable_cef109}" = "true" ]; then
    if [ "$os_machine" = "aarch64" ]; then
        if [ "${libc_lower_29}" = "true" ]; then
            preload_libs="${preload_libs} ./libm-2.31.so "
        fi
    fi
    # Arch: preloading libcef.so breaks NSS init (nss_error=-8023 -> SIGILL); dlopen path works
    preload_libs="${preload_libs} "
else
if [ "$os_machine" = "mips64" ]; then
    echo mips64el branch
    preload_libs="${preload_libs} ./plugins/dtwebview/libcef.so "
fi
fi

# Arch: devicePixelRatio 1.5 makes the sidesheet/webview size math wrong (720 CSS vs physical),
# which leaves a blank gutter and makes the close button unclickable. Force 1.
set -- --force-device-scale-factor=1 --remote-debugging-port=9222 "$@"

# ===== start capture: everything from here goes to the log ======
{
    echo "==================== dingtalk launch ===================="
    echo "time        : $(date '+%F %T %Z')"
    echo "script      : $0 $*"
    echo "user        : $(id -un 2>/dev/null) uid=$(id -u 2>/dev/null)"
    echo "os          : $(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-unknown}")"
    echo "kernel      : $(uname -srm)"
    echo "arch        : ${os_machine}"
    echo "glibc       : ${libc_version:-unknown} (parsed m=${libc_version_m} b=${libc_version_b}, lower=${libc_lower})"
    echo "session     : XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-} DISPLAY=${DISPLAY:-} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-}"
    echo "QT          : platform=${QT_QPA_PLATFORM:-} plugins=${QT_PLUGIN_PATH:-}"
    echo "preload_libs: ${preload_libs}"
    echo "LD_PRELOAD  : ${preload_libs}"
    echo "LD_LIBRARY_PATH: ${LD_LIBRARY_PATH:-<unset>}"
    echo "log file    : ${DT_LOG_FILE}"
    echo "========================================================="
} > "$DT_LOG_FILE" 2>&1
ln -sfn "$DT_LOG_FILE" "$DT_LOG_DIR/latest.log" 2>/dev/null
exec >> "$DT_LOG_FILE" 2>&1

# preload_libs 
echo preload_libs=${preload_libs}
if [ ! -z "${preload_libs}" ]; then
    LD_PRELOAD="${preload_libs}" ./com.alibabainc.dingtalk "$@"
    DT_RC=$?
else
    ./com.alibabainc.dingtalk "$@"
    DT_RC=$?
fi

# ===== record how the app ended =====
echo "---------------------------------------------------------"
echo "exit code   : ${DT_RC}"
case "${DT_RC}" in
    0)   echo "state       : exited normally" ;;
    132) echo "state       : SIGILL (illegal instruction) -- check for bad LD_PRELOAD entries above" ;;
    133) echo "state       : SIGTRAP" ;;
    134) echo "state       : SIGABRT (abort) -- usually a CEF LOG(FATAL), see nss_util / gpu lines above" ;;
    137) echo "state       : SIGKILL (killed, e.g. OOM or manual kill -9)" ;;
    139) echo "state       : SIGSEGV (segfault)" ;;
    *)   echo "state       : non-zero exit, see the last lines above" ;;
esac
echo "end time    : $(date '+%F %T %Z')"
echo "========================================================="
exit ${DT_RC}
