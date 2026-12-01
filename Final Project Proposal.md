**Final Project Proposal-ECE 351/357**

**Due Time: 3:00pm, Nov 6th, Friday, in the class. Each Team: 1 or 2 students**  
**Each team needs to submit a printed one-page proposal to the instructor in the class. The instructor will discuss your proposal to approve and finalize your topic for each team.**

**Requirement: The final project must be related to the FPGA development. It must include at least two parts: (1) Verilog based coding, (2) FPGA board-based real hardware deploying and testing.**

**Option 1: select one topic from the following topics as the baseline, fully implement the baseline first, then continue to make further designs (based on your own idea) from the baseline.**

1. Count every two seconds and show it on the LED in reverse order every two seconds: 10-9-8-7-6-5-4-3-2-1-0.

   2. Connect the FPGA board with a temperature sensor and show the current temperature on the LED. If it is too high or too low, make a warning signal or buzz sound.

   3. Receive the International Morse Code via serial communication from the computer, and then the FPGA board will decode it and show the decoded information on LED.

   4. Connect the FPGA with a camera or VGA interface, process the camera or VGA images by FPGA, like edge detection, color-to-grey transfer, etc.

   5. Connect the FPGA with some hardware (e.g., TV, robot, computer), remotely control the hardware (e.g., turn off the TV) with your FPGA buttons or FPGA connected sensors.

**Option 2: define your own project based on your personal interest. It will need the instructor’s**  
**approval.**

For ECE357 Students only: You will be required to implement Option 1 (one baseline only) and Option 2 together.

Note: If you can deploy an AI model (like human pose detection, hand-written digital recognition from camera) on the FPGA board and successfully show the demo, you will get bonus.

**Final Project Proposal ECE 351/357**

**Team Member(s): Ashton Tran, Juan Gongora**

**Title: FPGA Image Processing with a USB Webcam**

**Introduction:**

The project will use an FPGA to convert color images captured by a USB webcam to grayscale. The webcam will connect to a laptop, which will capture a still image, resize it to 64 x 64 pixels, and send the RGB pixel values to the FPGA through a USB serial connection. The FPGA will receive the pixels, calculate a grayscale value for each pixel using Verilog logic, and send the results back to the laptop. A Python program will display the original and processed images side by side. The laptop will handle image capture, resizing, serial communication, and display, while the FPGA will perform the grayscale conversion.

Additionally, I will add a black-and-white mode with an adjustable brightness threshold. In this mode, FPGA will compare each grayscale value with the selected threshold and output either black or white. Board switches will select the processing mode and threshold level. Then I will check the progressing logic in simulation using known RGB values. I will then program the FPGA and test the full system with both a test image and a webcam snapshot. The final demonstration will show the original snapshot, the grayscale output and the black-and-white output at two threshold settings.

**Work Plan and Milestone:**

1. **Verify serial communication.** Confirm the board’s USB serial interface and use a Verilog loopback test to verify that the FPGA can receive and return bytes.  
     
2. **Complete the baseline.** Simulate the grayscale module, deploy it to the FPGA, and compare the returned pixels with expected values from a small test image.  
     
3. **Add the extension and test the demo.** Implement switch-controlled thresholding and display the FPGA results from a webcam snapshot at two threshold settings.

**Predicted Challenges:**

- Keeping the laptop and FGPA synchronized during image transfers  
- Verify the grayscale arithmetic to prevent overflow