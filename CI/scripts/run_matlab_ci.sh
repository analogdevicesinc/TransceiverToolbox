#!/bin/bash
# Run a MATLAB (or other) command for CI:
#
# * Headless: MATLAB HDL workflows start Qt GUI components that abort with
#   "no Qt platform plugin could be initialized" when no display exists.
#   By default Qt uses its offscreen platform, which needs no X server and
#   keeps DISPLAY unset for child tools such as Vivado. Set USE_XVFB=1 to
#   run under a virtual X display instead. An existing DISPLAY is kept.
#
# * Isolated HOME: each run gets a fresh HOME so MATLAB Service Host state
#   (~/.MathWorks/ServiceHost) cannot collide between runs. Stale or shared
#   endpoints caused "Expected a single MSH endpoint, but found multiple"
#   and left MATLAB hung after exit(). XDG_RUNTIME_DIR and TMPDIR are also
#   moved under the isolated HOME, because Service Host can keep endpoint
#   state there too. Set ML_KEEP_HOME=1 to disable all of this.
#
# * libudev preload: Vivado 2025.x processes started from MATLAB (for example
#   launch_runs during "Create Project") abort in containers with
#   "realloc(): invalid pointer" / "Abnormal program termination (6)" unless
#   the system libudev is preloaded. Set ML_NO_UDEV_PRELOAD=1 to disable.
#
# * Optional timeout: set ML_TIMEOUT=<seconds> to kill a hung command.
#   Shortly before the timeout fires, diagnostics are printed: the process
#   tree, the Service Host state, and the tails of MathWorks logs.
#
# Usage: run_matlab_ci.sh <command> [args...]

if [ "${ML_KEEP_HOME:-0}" != "1" ]; then
    ML_HOME="$(mktemp -d "${TMPDIR:-/tmp}/mlhome.XXXXXX")"
    export HOME="$ML_HOME"
    mkdir -p "$ML_HOME/xdg-runtime" "$ML_HOME/tmp"
    chmod 700 "$ML_HOME/xdg-runtime"
    export XDG_RUNTIME_DIR="$ML_HOME/xdg-runtime"
    export TMPDIR="$ML_HOME/tmp"
    echo "Using isolated HOME=$HOME (XDG_RUNTIME_DIR and TMPDIR inside it)"
fi

UDEV_LIB=/lib/x86_64-linux-gnu/libudev.so.1
if [ "${ML_NO_UDEV_PRELOAD:-0}" != "1" ] && [ -e "$UDEV_LIB" ]; then
    case " ${LD_PRELOAD:-} " in
        *" $UDEV_LIB "*) ;;
        *) export LD_PRELOAD="$UDEV_LIB${LD_PRELOAD:+ $LD_PRELOAD}" ;;
    esac
    echo "Using LD_PRELOAD=$LD_PRELOAD"
fi

# Print state that helps explain a hung MATLAB. Output goes to the CI log.
ml_diag() {
    echo "===== run_matlab_ci diagnostics ($(date -u +%FT%TZ)) ====="
    echo "--- uid/gid: $(id)"
    echo "--- environment"
    env | grep -E '^(HOME|USER|LOGNAME|TMPDIR|XDG_|DISPLAY|QT_|MW_|MATLAB)' | sort
    echo "--- process tree"
    ps -eo pid,ppid,etime,time,stat,rss,args --forest 2>/dev/null | cut -c1-250
    echo "--- CPU time of MATLAB processes, 20s apart (rising = working, flat = stuck)"
    ps -C MATLAB -o pid,time,stat,wchan:32 2>/dev/null
    sleep 20
    ps -C MATLAB -o pid,time,stat,wchan:32 2>/dev/null
    for d in "$HOME/.MathWorks" "${XDG_RUNTIME_DIR:-/nonexistent}" /tmp/.MathWorks*; do
        [ -e "$d" ] || continue
        echo "--- files under $d"
        find "$d" -maxdepth 6 \( -type f -o -type s -o -type l \) -printf '%TT %10s %p\n' 2>/dev/null | sort | tail -n 80
    done
    echo "--- newest MathWorks logs"
    find "$HOME/.MathWorks" "${TMPDIR:-/tmp}" -type f \( -name '*.log' -o -name '*.txt' \) \
        -mmin -120 -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n 6 | cut -d' ' -f2- |
    while read -r f; do
        echo "----- tail $f"
        tail -n 40 "$f" 2>/dev/null
    done
    echo "===== end diagnostics ====="
}

XVFB_PID=""
if [ -z "$DISPLAY" ]; then
    if [ "${USE_XVFB:-0}" = "1" ] && command -v Xvfb >/dev/null 2>&1; then
        # Randomize the display number to avoid conflicts between parallel jobs
        DISPLAY_ID=":$(shuf -i 10-1000 -n 1)"
        Xvfb "$DISPLAY_ID" -nolisten tcp &
        XVFB_PID=$!
        export DISPLAY="$DISPLAY_ID"
        export SWT_GTK3=0
        sleep 2
        echo "Running under Xvfb DISPLAY=$DISPLAY"
    else
        export QT_QPA_PLATFORM=offscreen
        echo "Running headless with QT_QPA_PLATFORM=offscreen"
    fi
else
    echo "Using existing DISPLAY=$DISPLAY"
fi

if [ -n "${ML_TIMEOUT:-}" ]; then
    # Watchdog: dump diagnostics 60s before the timeout, while the hung
    # processes still exist.
    DIAG_AT=$(( ML_TIMEOUT > 90 ? ML_TIMEOUT - 60 : ML_TIMEOUT / 2 ))
    ( sleep "$DIAG_AT" && ml_diag ) &
    WATCHDOG_PID=$!
    timeout -k 60 "$ML_TIMEOUT" "$@"
    EC=$?
    pkill -P "$WATCHDOG_PID" 2>/dev/null
    kill "$WATCHDOG_PID" 2>/dev/null
    if [ $EC -eq 124 ] || [ $EC -eq 137 ]; then
        echo "ERROR: command timed out after ${ML_TIMEOUT}s" >&2
        echo "--- processes left after timeout"
        ps -eo pid,ppid,etime,stat,args --forest 2>/dev/null | cut -c1-250
    fi
else
    "$@"
    EC=$?
fi

if [ -n "$XVFB_PID" ]; then
    kill -9 "$XVFB_PID" 2>/dev/null || true
fi
if [ -n "${ML_HOME:-}" ]; then
    rm -rf "$ML_HOME"
fi
exit $EC
