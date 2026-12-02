# ECE351-Project

## FPGA Image Processing with a USB Webcam

This ECE351 Option 1.4 project uses a Basys 3 FPGA to process 64 × 64 RGB images captured on a laptop. The laptop handles capture, resizing, UART transfer, and display; the FPGA performs the grayscale conversion and, in the planned extension, adjustable black-and-white thresholding.

## Progress

- **Milestone 1:** UART loopback hardware test passed (256/256 bytes).
- **Milestone 2:** Grayscale module passed all seven simulation cases. The simplified integration test and image hardware comparison are pending.
- **Milestone 3:** Switch-controlled thresholding and webcam demonstration are assigned to the teammate and remain unimplemented.

## Run the tests

Use Vivado for simulation and FPGA programming. Add RTL files as Design Sources, testbench files as Simulation Sources, and `constraints/basys3.xdc` as Constraints. Select the appropriate simulation top and Run All.

| Test | Simulation top / hardware design top |
| --- | --- |
| UART loopback | `uart_loopback_tb` / `uart_loopback` |
| Grayscale arithmetic | `gray_tb` (simulation only) |
| Integrated grayscale | `top_tb` / `top` |

In PowerShell, from the repository root:

```powershell
python -m pip install pyserial numpy
python host/uart_echo_test.py COM9
python host/milestone2_frame.py --port COM9
```

Use your board's COM port and program the corresponding bitstream before each hardware test. The revised Milestone 2 files were reported implemented locally and must be synchronized with the repository before running their tests from a fresh clone. Do not claim a pass until the actual test output confirms it.

See [PLAN.md](PLAN.md) for the simplified protocol, architecture, task division, and verification criteria. The [original proposal](Final%20Project%20Proposal.md) records the project scope.
