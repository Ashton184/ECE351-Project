# Plan: FPGA Image Processing with a USB Webcam (Option 1.4)

## Objective

Use a laptop-connected USB webcam to capture a still image, resize it to 64 × 64 RGB pixels, and transfer it over USB UART to a Basys 3 FPGA. The FPGA processes each pixel and returns an 8-bit result to the laptop for display. The baseline is grayscale conversion; the extension is switch-controlled black-and-white thresholding. Object detection, real-time video, frame buffers, FIFOs and neural networks are outside the project scope.

## Architecture

- Laptop: capture/resize images, send RGB bytes, receive processed bytes, and display images.
- Basys 3: 100 MHz clock, UART at 115200 baud (8N1), a simple pixel FSM, combinational grayscale arithmetic, and (Milestone 3) a threshold comparator.
- FPGA grayscale: `gray = (77*R + 150*G + 29*B) >> 8`. RGB inputs and output are 8-bit unsigned; 16-bit products and sum prevent overflow (maximum sum 65,280).
- FPGA black-and-white: `gray >= threshold ? 255 : 0`. Planned switch mapping: SW15 selects mode (0 = gray, 1 = black-and-white); SW7:SW0 select the threshold (0–255). Verify pin assignments before hardware deployment.

## Simplified frame protocol

1. The host sends the two-byte header `0xAA 0x55` (no mode byte or acknowledgment).
2. For each of 4,096 pixels in row-major order, the host sends R, G, B and waits for one processed byte before continuing.
3. The FPGA returns to header search after the last pixel. A 500 ms receive timeout returns the FSM to header search if a pixel is incomplete or a response is lost and the host stops sending. A host response timeout of 1 s aborts the frame; restart from a new header after recovery.
4. The FPGA only searches for a header while idle, so header byte values may appear in RGB data.

The top-level FSM has six states: SYNC1, SYNC2, RX_R, RX_G, RX_B, and SEND. The RGB registers hold one complete pixel before the grayscale output is captured. The host's one-pixel-at-a-time handshake avoids concurrent transmissions.

## Milestones and responsibilities

| Milestone | Owner | Status |
| --- | --- | --- |
| 1. UART loopback | Ashton Tran | Hardware passed: 256/256 byte values; behavioral simulation result not recorded. |
| 2. Grayscale arithmetic | Ashton Tran | Vivado simulation passed: 7/7 test vectors. |
| 2. Integrated grayscale baseline | Ashton Tran | Simplified RTL, rewritten testbench, and Python test reported implemented locally. Revised simulation and hardware tests pending. |
| 3. Switch-controlled thresholding and webcam demo | Juan Gongora | RTL, constraints, testbenches and webcam script implemented. Verilator: bw_tb 24/24, top_bw_tb 144/144 pixels. Vivado simulation and hardware tests pending (Ashton). |
| Final integration/demo | Both | Pending. |

## Files

- `rtl/uart_rx.v`, `rtl/uart_tx.v`, `rtl/uart_loopback.v`: preserve the verified UART baseline.
- `rtl/gray.v`: combinational grayscale module.
- `rtl/top.v`: simplified frame/pixel FSM.
- `sim/uart_loopback_tb.v`, `sim/gray_tb.v`, `sim/top_tb.v`: module and integration tests.
- `sim/bw_tb.v`, `sim/top_bw_tb.v`: Milestone 3 threshold unit test and integrated gray/B&W test.
- `host/uart_echo_test.py`: serial loopback hardware check.
- `host/milestone2_frame.py`: synthetic test image and NumPy comparison.
- `rtl/bw.v`, updated `rtl/top.v`, switch/LED constraints in `constraints/basys3.xdc`, `host/milestone3_webcam.py`: Milestone 3 (Juan Gongora).

Milestone 2 source changes were reported in the local working copy; synchronize them with this repository before running these instructions from a fresh clone.

## Verification

- Milestone 1: program `uart_loopback` and run the host echo test. Reported result: 256 passed, 0 failed.
- Milestone 2: `gray_tb` passed seven known RGB cases. The earlier integration simulation failed in later frames (8,179 failures); the reported diagnosis was an overflowing testbench reply log and unconditional PASS reporting. The rewritten `top_tb` resets the log per frame and reports failures accurately; rerun in Vivado before claiming success.
- Program `top`, run `python host/milestone2_frame.py --port COM9` (adjust COM port if necessary), and require all 4,096 FPGA results to exactly equal the NumPy integer reference. This hardware test is pending.
- Milestone 3: simulate threshold boundary cases, confirm switch pin constraints, test both modes on hardware, then display the same webcam snapshot as original, grayscale, and black-and-white at two threshold settings.
