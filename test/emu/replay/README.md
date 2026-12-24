# Receive data of a real board, replayed on the emulator

The other tests of `test/IIOv1EmuTests.m` receive a ramp that the tests write
themselves. The captures in this folder are bytes that a board produced, with
what pyadi-iio made of them on that board. `rxReplayOfBoardCapture` hands the
same bytes to `adi.AD9361.Rx` through libiio v1's emu backend and expects the
same values.

## Where the data is from

- Board: ADRV9361-Z7035 on the ADRV1CRR-FMC carrier, Kuiper Linux 2023_R2_P1
  (kernel `6.1.70-284114-g2e8908932dfd`, HDL `adrv9361z7035_ccfmc` LVDS,
  branch `hdl_2023_r2`, commit `2156ac7e874a`).
- Host: pyadi-iio 0.0.21 on libiio 0.26, over the network backend,
  2026-12-24.
- Settings: sampling rate 3.84 MS/s, RX and TX LO 2.4 GHz, RX bandwidth 4 MHz,
  4096 samples in a buffer. The fourth buffer after the settings is kept.

| Capture | Channels | What it is |
|---|---|---|
| `loopback_tone_1ch` | RX1 | Digital loopback of the AD9361 (`loopback` = 1), DDS tone of +240 kHz at scale 0.5 on TX1 |
| `adc_2ch` | RX1, RX2 | Loopback off, slow attack AGC, nothing cabled: noise and pickup of the bench |

## Files of a capture

| File | Content |
|---|---|
| `cf-ad9361-lpc_buf0.bin` | The bytes of the libiio buffer: int16 little-endian, I then Q of each enabled channel, sample after sample. Under this name the emu backend replays it as the data of `cf-ad9361-lpc`. |
| `pyadi_rx.bin` | What `rx()` of pyadi-iio returned for that buffer: column after column, I then Q of each sample, int16 little-endian. |
| `capture.json` | Settings read back from the board, SHA-256 of the buffer, smallest and largest I and Q of each column. |

## The check in CI

`pyadi_rx.bin` was written on the board, by libiio 0.26. The port runs on
libiio v1, so `generate.sh` replays every buffer to pyadi-iio on libiio v1's
emu backend (`pyadi_reference.py`) and the workflow fails when the result is
not the committed file, byte for byte:

    test/emu/replay/generate.sh <libiio-conv>/deps/install <output folder>

`rxReplayToneIsAtPlus240kHz` does not rest on pyadi-iio: the tone of
`loopback_tone_1ch` has to be in bin 256 of a 4096 point FFT. With I and Q
exchanged it would be in bin 3840.
