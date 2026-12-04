# ECE351-Project

## FPGA Image Processing with a USB Webcam

This ECE351 Option 1.4 project uses a Basys 3 FPGA to process 64 × 64 RGB images captured on a laptop. The laptop handles capture, resizing, UART transfer, and display; the FPGA performs the grayscale conversion and, in the planned extension, adjustable black-and-white thresholding.

## Progress

- **Milestone 1:** UART loopback hardware test passed (256/256 bytes).
- **Milestone 2:** Grayscale module passed all seven simulation cases. The hardware test passed: all 4,096 grayscale values matched the NumPy reference in 66.1 s (Windows, COM9). The revised integration simulation is pending.
- **Milestone 3:** Thresholding RTL (`rtl/bw.v`, updated `rtl/top.v`), switch/LED constraints, testbenches (`sim/bw_tb.v`, `sim/top_bw_tb.v`) and the webcam script (`host/milestone3_webcam.py`) are implemented. Both testbenches pass in Verilator (bw_tb: 24/24 incl. all 65,536 input pairs; top_bw_tb: 144/144 pixels). Vivado simulation and hardware tests are pending.

## Run the tests

Use Vivado for simulation and FPGA programming. Add RTL files as Design Sources, testbench files as Simulation Sources, and `constraints/basys3.xdc` as Constraints. Select the appropriate simulation top and Run All.

| Test | Simulation top / hardware design top |
| --- | --- |
| UART loopback | `uart_loopback_tb` / `uart_loopback` |
| Grayscale arithmetic | `gray_tb` (simulation only) |
| Integrated grayscale | `top_tb` / `top` |
| Threshold comparator | `bw_tb` (simulation only) |
| Integrated gray + threshold | `top_bw_tb` / `top` |

In PowerShell, from the repository root:

```powershell
python -m pip install pyserial numpy
python host/uart_echo_test.py COM9
python host/milestone2_frame.py --port COM9
python -m pip install opencv-python matplotlib
python host/milestone3_webcam.py --port COM9 --thresholds 64 192
```

**Milestone 3 switches:** SW15 selects the mode (0 = grayscale, 1 = black-and-white) and SW7:SW0 set the threshold (SW0 = LSB). The FPGA reads the switches when a frame header arrives, so new settings apply to the next frame; LD15 and LD7:LD0 show the settings in use. The webcam script captures one snapshot, prompts for the switch settings before each run, checks every pixel against NumPy, and saves the images in `results/`.

Use your board's COM port and program the corresponding bitstream before each hardware test. The revised Milestone 2 files were reported implemented locally and must be synchronized with the repository before running their tests from a fresh clone. Do not claim a pass until the actual test output confirms it.


## macOS setup (MacBook)

The Python host scripts and webcam work on macOS; [Vivado is not supported natively](https://docs.amd.com/r/en-US/ug973-vivado-release-notes-install-license/Supported-Operating-Systems). Use a Windows or supported Linux computer to synthesize, simulate and program the FPGA.

1. Open Terminal and navigate to the project folder. Clone the repository first if needed, and make sure the Milestone 2 source files are up to date.

   ```bash
   git clone https://github.com/Ashton184/ECE351-Project.git
   cd ECE351-Project
   python3 -m venv .venv
   source .venv/bin/activate
   python -m pip install pyserial numpy opencv-python matplotlib
   ```

2. Program the appropriate bitstream with Vivado on Windows or Linux. **JTAG programming is lost if board power is removed.** If moving the board to the MacBook, program the on-board SPI flash and select SPI boot as described in the [Basys 3 reference manual](https://digilent.com/reference/_media/reference/programmable-logic/basys-3/basys3_rm.pdf). Confirm that the DONE LED is lit.

3. Connect the Basys 3 PROG USB port to the Mac using a data-capable cable and USB-C adapter if needed. Identify the serial port:

   ```bash
   python -m serial.tools.list_ports -v
   ```

   Select the actual UART device (typically `/dev/cu.usbserial-...`). Do not use a Windows COM port name. Close other serial applications before testing.

4. With the grayscale bitstream programmed, run the test using the actual device name in place of the example:

   ```bash
   python host/milestone2_frame.py --port /dev/cu.usbserial-XXXX
   ```

   The expected result is an exact match of all 4,096 pixels. Windows verification passed in 66.1 s; macOS verification is not yet recorded.

5. For Milestone 3, grant [camera access in System Settings → Privacy & Security → Camera](https://support.apple.com/en-euro/guide/mac-help/mchlf6d108da/27/mac/27), program the new threshold-capable bitstream, and run `python host/milestone3_webcam.py --port /dev/cu.usbserial-XXXX` (use `--simulate` to test capture and display without the board). Capture one snapshot and process it once in grayscale (SW15 = 0) and twice in black-and-white (SW15 = 1) with different SW7:SW0 thresholds. Display the four images side by side. Keep the switches stable during each frame.

See [PLAN.md](PLAN.md) for the simplified protocol, architecture, task division, and verification criteria. The [original proposal](Final%20Project%20Proposal.md) records the project scope.
