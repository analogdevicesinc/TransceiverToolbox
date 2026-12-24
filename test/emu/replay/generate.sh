#!/bin/sh
# pyadi_rx.bin of the board captures in this folder, made again by pyadi-iio
# on libiio v1's emu backend.
#
#   generate.sh <libiio v1 prefix> <output folder>
#
# Installs pyadi-iio and the Python bindings of libiio v1 (the commits below)
# into a virtual environment in <output folder>, replays the bytes of every
# capture to adi.ad9361 with pyadi_reference.py, on the libiio v1 library in
# <libiio v1 prefix> (libiio-conv/deps/install) and fmcomms2-3.xml of
# test/emu, and writes to <output folder>:
#
#   <capture>/pyadi_rx.bin    what rx() returned
#
# The committed pyadi_rx.bin files are what pyadi-iio returned on the board,
# see README.md. This output must be the same, byte for byte.
set -eu
PYADI_COMMIT=b804192fa75b842f0d1ee1f75b548def6d93248b
# The bindings of the libiio that libiio-conv/deps/build-libiio.sh builds
LIBIIO_COMMIT=cee4310e47198ba2d20e55b482061e3ab30d35d2
CAPTURES="loopback_tone_1ch adc_2ch"

[ $# -eq 2 ] || { echo "usage: $0 <libiio v1 prefix> <output folder>" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
prefix=$(cd "$1" && pwd)
mkdir -p "$2"
out=$(cd "$2" && pwd)
lib="$prefix/lib/libiio.so.1"
[ -f "$lib" ] || { echo "no $lib" >&2; exit 1; }

python3 -m venv "$out/venv"
"$out/venv/bin/pip" install --quiet numpy \
	"pylibiio @ git+https://github.com/analogdevicesinc/libiio@$LIBIIO_COMMIT#subdirectory=bindings/python"
# --no-deps: pyadi-iio asks for pylibiio, which would be taken from the index
"$out/venv/bin/pip" install --quiet --no-deps \
	"pyadi-iio @ git+https://github.com/analogdevicesinc/pyadi-iio@$PYADI_COMMIT"

for c in $CAPTURES; do
	mkdir -p "$out/$c"
	"$out/venv/bin/python" "$here/pyadi_reference.py" "$lib" "$here/../fmcomms2-3.xml" \
		"$here/$c" "$out/$c/pyadi_rx.bin"
done
