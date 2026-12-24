#!/usr/bin/env python3
"""pyadi-iio's rx() of a recorded buffer, through libiio v1's emu backend.

A capture folder holds cf-ad9361-lpc_buf0.bin, the bytes of one libiio buffer
read from a board, and capture.json (channels, samples). The bytes are replayed
to pyadi-iio (adi.ad9361) and what rx() returns is written to the output file:
column after column, I then Q of each sample, int16 little-endian. This is the
layout of pyadi_rx.bin, which pyadi-iio wrote on the board from the same bytes.

usage: pyadi_reference.py <libiio.so.1> <context.xml> <capture folder> <output file>
"""
import ctypes.util
import json
import os
import shutil
import sys
import tempfile

DEVICE = "cf-ad9361-lpc"


def main():
    lib, xml, capture, out = sys.argv[1:5]
    # The bindings look libiio up by name: hand them the pinned v1 library and
    # not one that is installed on the system
    find = ctypes.util.find_library
    ctypes.util.find_library = lambda name: lib if name == "iio" else find(name)
    import iio
    import numpy as np
    import adi

    if iio.version[0] != 1:
        sys.exit("libiio %s is not v1" % (iio.version,))
    with open(os.path.join(capture, "capture.json")) as f:
        meta = json.load(f)
    channels, n = meta["channels"], meta["samples"]
    with tempfile.TemporaryDirectory() as tmp:
        shutil.copy(xml, os.path.join(tmp, "context.xml"))
        shutil.copy(os.path.join(capture, DEVICE + "_buf0.bin"), tmp)
        sdr = adi.ad9361(uri="emu:" + os.path.join(tmp, "context.xml"))
        sdr.rx_enabled_channels = channels
        sdr.rx_buffer_size = n
        x = sdr.rx()
        sdr.rx_destroy_buffer()
    x = [x] if len(channels) == 1 else x
    ref = np.empty((len(channels), n, 2), dtype="<i2")
    for c, col in enumerate(x):
        if len(col) != n or not np.iscomplexobj(col):
            sys.exit("column %d: %d %s samples, wanted %d complex" % (c, len(col), col.dtype, n))
        if np.any(col.real != np.round(col.real)) or np.any(col.imag != np.round(col.imag)):
            sys.exit("column %d is not whole numbers" % c)
        ref[c, :, 0] = col.real
        ref[c, :, 1] = col.imag
    with open(out, "wb") as f:
        f.write(ref.tobytes())
    print("%s: %d columns of %d samples from pyadi-iio %s on libiio %d.%d"
          % (out, len(x), n, adi.__version__, iio.version[0], iio.version[1]))


if __name__ == "__main__":
    main()
