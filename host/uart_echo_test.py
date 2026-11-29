#!/usr/bin/env python3
"""
uart_echo_test.py - hardware test for the milestone 1 UART loopback.

What it does:
  1. Opens the serial port that the Basys 3 USB-UART bridge shows up on.
  2. For every byte value 0..255:
       a. Clears any old bytes sitting in the input buffer.
       b. Sends the byte to the FPGA.
       c. Waits up to 1 second for the echoed byte.
       d. Compares the echo with the sent byte.
  3. Prints PASS/FAIL for each byte and a final summary.
  The test passes only if all 256 values echo back correctly.

Usage:
  pip install pyserial
  python host/uart_echo_test.py COM3          (Windows; use your port name)
  python host/uart_echo_test.py COM3 --baud 115200

Serial settings must match the FPGA design: 115200 baud, 8 data bits,
no parity, 1 stop bit (8N1).
"""

import argparse
import sys

import serial  # pyserial: provides the serial port object


TIMEOUT_SECONDS = 1.0   # how long to wait for each echo before failing


def run_echo_test(port_name: str, baud: int) -> int:
    """Run the 256-value echo test. Returns 0 if all pass, 1 otherwise."""

    # Open the port. timeout=1.0 makes read() return after 1 s if no byte
    # arrives, instead of blocking forever.
    try:
        ser = serial.Serial(
            port=port_name,
            baudrate=baud,
            bytesize=serial.EIGHTBITS,    # 8 data bits
            parity=serial.PARITY_NONE,    # no parity bit
            stopbits=serial.STOPBITS_ONE, # 1 stop bit
            timeout=TIMEOUT_SECONDS,
        )
    except serial.SerialException as err:
        print(f"ERROR: could not open {port_name}: {err}")
        return 1

    passed = 0
    failed = 0

    with ser:
        for value in range(256):
            # Step a: clear old bytes. If a byte was left over from an earlier
            # test, read() could return it instead of the new echo and cause a
            # false failure.
            ser.reset_input_buffer()

            # Step b: send one byte. write() takes bytes, so wrap the value.
            ser.write(bytes([value]))

            # Step c: wait for the echo. read(1) returns b'' if nothing arrives
            # within the timeout.
            reply = ser.read(1)

            if len(reply) == 0:
                # No echo within 1 second: this counts as a failure.
                failed += 1
                print(f"FAIL: sent 0x{value:02X}, no echo within "
                      f"{TIMEOUT_SECONDS:.0f} s")
                continue

            # Step d: compare the echo with what we sent.
            echoed = reply[0]
            if echoed == value:
                passed += 1
                print(f"PASS: sent 0x{value:02X}, echoed 0x{echoed:02X}")
            else:
                failed += 1
                print(f"FAIL: sent 0x{value:02X}, echoed 0x{echoed:02X}")

    print("-" * 40)
    print(f"Passed: {passed}   Failed: {failed}")
    if failed == 0:
        print("ALL 256 VALUES ECHOED CORRECTLY")
        return 0
    print("SOME VALUES FAILED")
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(description="UART loopback echo test")
    parser.add_argument("port", help="serial port name, e.g. COM3")
    parser.add_argument("--baud", type=int, default=115200,
                        help="baud rate (must match the FPGA design)")
    args = parser.parse_args()
    return run_echo_test(args.port, args.baud)


if __name__ == "__main__":
    sys.exit(main())
