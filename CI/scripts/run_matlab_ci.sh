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
#   and left MATLAB hung after exit(). Set ML_KEEP_HOME=1 to disable.
#
# * Optional timeout: set ML_TIMEOUT=<seconds> to kill a hung command.
#
# Usage: run_matlab_ci.sh <command> [args...]

if [ "${ML_KEEP_HOME:-0}" != "1" ]; then
    ML_HOME="$(mktemp -d "${TMPDIR:-/tmp}/mlhome.XXXXXX")"
    export HOME="$ML_HOME"
    echo "Using isolated HOME=$HOME"
fi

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
    timeout -k 60 "$ML_TIMEOUT" "$@"
    EC=$?
    if [ $EC -eq 124 ] || [ $EC -eq 137 ]; then
        echo "ERROR: command timed out after ${ML_TIMEOUT}s" >&2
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
