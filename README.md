# Heterogeneous computing - hardware-on-demand

![alife enginegif](./Assets/demo.gif)

> Modern silicon lithography is so precise, we can put an entire system into a single chip.
> 
> Animation largely based on work of Seth Eckert ([source](https://dribbble.com/shots/1637863-Motherboard-WIP))

It is clear that for many domains, we cannot afford to leave silicon performance on the table

This series of project experiments with the main parts of modern heterogeneous computer systems. The main goal was to examine the relevant abstractions, performant use cases and limitations, along with limitations and best practices.

Popular specifications, runtimes and libraries were examined too, as these greatly broaden modeling capabilities of modern software.

Using (general-purpose) CPU to its fullest has a great impact on performance, but for the most demanding of use cases, specialized hardware is required. Some commonly seen examples these days are:

- GPUs - highly parallelized processors, used for matrix operations, often in 3D graphics and machine learning

- Floating-point Processing Units (FPUs) - circuits specialized to execute floating point math

- Digital Signal Processors (DSPs) - specialized instructions and large accumulator registers for numeric algorithms (fold/reduce/accumulate, transform/map)

- Embedded Processors - usually packaged with various sensing, actuating and communication peripherals, all the while minimizing energy consumption, and often providing real-time guarantees

## Contents

1. FPGA intro

2. CPU in FPGA - Custom video processing system

3. SoC - HLD design of a peripheral controller and its software

Analysis of CPUs and GPUs can be found in the neighboring `HPC - CPU` and `GPC - GPU` repos.

---

## FPGA intro

One trend noticeable with DSPs and GPUs covered in neighboring repos is that the problems we are solving have to be adapted to them. We are rewarded with stellar performance after doing so, but in certain cases, the problem is fixed and the hardware has to adapt to the solution.

If we tried to do so using the standard ASIC (Application Specific Integrated Circuit) manufacturing process, the cost would inhibit prototyping, as ASIC production lines only recoup their upfront development costs after millions, if not billions of produced chips.

Luckily, there are such things as Programmable Logic Devices - PLDs. Many types were used historically (PAL, GAL, CPLD), but the dominant technology today is FPGA (Field Programmable Gate Array).

- built on the same technology as RAM

- can be programmed many times, and it holds its configuration until loss of power, so it is often paired with a flash memory which programs it upon each startup

The general process for developing a digital system for a FPGA is as follows:

- model design: using a Hardware Description Language (VHDL, Verilog, SystemC), describe the hardware in a functional manner: $function(inputs)->outputs$, resulting in a *Register-transfer level (RTL)* model

<img title="" src="./Assets/model.png" alt="" width="347">

- logic synthesis: give that RTL model to a Synthesis tool, which will assemble a collection of standard logic gates which achieve the described function, resulting in a *gate-level netlist*

<img title="" src="./Assets/gateLevelNetlist.png" alt="" width="516">

- mapping: a vendor-provided tool translates the generic gate-level netlist to primitives available on a particular VHDL chip

- placing and routing: the list of concrete primitives has to be allocated on the available hardware surface, similarly how your allocator needs to find appropriately-sized memory blocks for your requests while avoiding internal and external fragmentation. The result here is a configuration file which describes which FPGA elements implement which primitive, and how they are linked together

<img title="" src="./Assets/fpgaPlacement.png" alt="" width="711">

<sup>[⌃ Go back to top ⌃](#contents)</sup>

---

## FPGA + CPU - Video processing

![zrad.gif](./Assets/zrad/demo.gif)

### Motivation

As a showcase of a system we might make with the help of FPGA is a video encoder. Consider:

- input video formats can easily change when we switch cameras for instance (resolution, color depth and encoding)

- the primary subject of recordings can vary, resulting in different compression priorities (preserve luminance, or color, or clear motion etc.)

- new, faster or more efficient encoding algorithms might become available (h264 -> h265)

- a better implementation of the encoding algorithm might become available

- clients might request additional operations in the video processing pipeline, like edge detection, face detection, auto color correction etc.

### Hardware

The FPGA circuit cannot quite function on its own, as it at the very least requires a power supply and clock provider, a programming interface and some IO to input data and extract the result it calculates. The system performance also greatly benefits from having a dedicated RAM module and persistent memory to hold the FPGA configuration data.

One such system by the name of **[ULX3S FPGA board](https://radiona.org/ulx3s)** was selected - a open-source FPGA dev board with plenty of IO and ready to be used out-of-the-box.

![](./Assets/zrad/ulx3s.png)

### Solution

The details of the project can be found in `./zrad/zrad.pdf`, but the following diagram shows what was made:

<img title="" src="./Assets/zrad/diagram.png" alt="" width="676">

- raw 480p, yuv420p video at 5 fps was used as data input

- h264 codec was used to encode, through Ffmpeg and the libx264 codec implementation

- to support this software, a custom Linux distribution was made using Buildroot

- the distro was run on the [Saxon SoC](https://github.com/SpinalHDL/SaxonSoc)
  
     - a complete computer system
  
     - described using [SpinalHDL](https://github.com/spinalhdl/spinalhdl) (HDL based on Scala which produces VHDL files)
  
     - contains a [VexRiscV](https://github.com/spinalhdl/vexriscv) CPU core, MMU, memory bus, and glue logic

- software was packaged on a SD card, while the bootloader got copied to the flash. Upon startup, everything is copied to the SDRAM, after which the FPGA is flashed

![](./Assets/zrad/linux.png)

What did we achieve with this setup?

- The initial goal of having a configurable encoder was met, as the video pipeline parameters could be modified with a simple configuration file update.

- If the desired software configuration was not possible, the usage of an OS instead of a bare metal environment allowed for swapping of video processing tools and codec libraries.

- Finally, after the processing pipeline configuration and software were settled, the FPGA allowed for testing of several soft CPU implementations and their configuration, as well as memory layout changes.

Keeping in mind that this was just a proof-of-concept project, sporting

- 27808 kB of working memory

- a single-core CPU (cca. 2000 LUTs, 1.21 DiPS/MHz)

- working at ULX3S's 25MHz

- with a total power usage of 81 mW

no groundbreaking benchmark records were set, but the attachment at the end of `zrad.pdf` includes performance measurements non the less.

![](./Assets/zrad/results.png)

Details of how an actual system would be designed are included in chapter 5.3.1.

<sup>[⌃ Go back to top ⌃](#contents)</sup>

---

## CPU + FPGA - FPGA peripheral controller

### FPGA vs ASIC

The reprogramability of FPGAs is a very desirable feature, but when it comes to computer systems, the various responsibilities they need to handle require other capabilities too, some of which are better suited for ASIC hardware.

A **very** general, rule-of-thumb analysis that we might use as a guide for choosing between the two, based on specs of low-end Artix and high-end Versal FPGAs, compared to 14 nm to 3 nm (Cortex-M4 or Intel Skylake, to Intel Arrow Lake), is in the following table:

| Aspect                               | FPGA (Typical)                       | ASIC (Typical)                       |
| ------------------------------------ | ------------------------------------ | ------------------------------------ |
| Reconfiguration                      | **Unlimited reprogramming in field** | 0 reconfigurations after fabrication |
| Development time                     | **1-12 months**                      | 12-36 months                         |
| NRE (Non-Recurring Engineering) Cost | **€ 10k-500k**                       | € 1M-500M+                           |
| Prototype availability               | **Hours to days**                    | Months after tape-out                |
| Unit cost @ 1k units                 | **€ 20-5,000**                       | € 100-10,000                         |
| Unit cost @ 1M units                 | Still € 20-5,000                     | **€ 1-100**                          |
| Logic density overhead               | Baseline                             | **10-40x higher density than FPGA**  |
| Maximum clock frequency              | 100 MHz-1 GHz                        | **500 MHz-5 GHz+**                   |
| Throughput per watt                  | 1x                                   | **5-50x FPGA**                       |
| Dynamic power                        | 2-20x ASIC for same function         | **Baseline**                         |
| Area for same logic                  | 10-40x larger than ASIC              | **Baseline**                         |
| Performance for same algorithm       | 1x                                   | **2-10x FPGA**                       |
| Production volume break-even         | Usually <10k-100k units              | Usually >10k-100k units              |
| Failure risk after deployment        | **Can be patched**                   | Requires new silicon spin            |
| Cost of design mistake               | **Upload new bitstream - € 0**       | € 100k-10M+ re-spin                  |

So, ASICs are much faster and more efficient then FPGAs, but not great in case of dynamic requirements.

Wouldn't it be nice if we could use both...

### System on a Chip

<img title="" src="./Assets/soc/soc.png" alt="" width="633">

- fixed/hard ASIC CPU paired with a fast RAM, tasked with known, unchanging responsibilities.
  
     - usually in charge of business logic and system control

- configurable/soft FPGA logic tasked with dynamic, changing responsibilities. It can instantiate tailor-made
  
     - DSP cores (e.g. FFT, FIR etc.)
  
     - control logic blocks (e.g. single clock cycle event analysis)
  
     - peripheral controllers (e.g. specialized Ethernet controller with real-time packet analysis)
  
     - stream multiprocessors with adjusted execution unit ratios
  
     - and more

### HLD using ZedBoard (Zynq-7000)

To explore how actual development of a SoC might look like, a simple computer system was created. Zynq Evaluation & Development Board (*ZedBoard*) hosted the FPGA configuration and hard CPU software, while the hardware modeling itself was done on the *High Level Design* level (roughly black-box usage of components), using the Xilinx's Vivado/Vitis software package.

<img title="" src="./Assets/soc/zedboard.gif" alt="zedboard.gif" width="398">

ZedBoard is a ready-made dev board, containing:

- a FPGA chip

- 2 ARM Cortex A9 cores with L1 and L2 cache

- DDR3 RAM

- a lot of IO (GigE, USB, UART, CAN, I2C, SPI, ...)

- and everything else needed for a computer system (clock, DAM, timers, power).

For our project, a embedded equivalent of a *Hello World* was done: a custom LED peripheral controller was described using VHDL and synthesized into an RTL

![](./Assets/soc/socRTL.png)

The circuit was developed into a IP core, and verified using a simulated test bench:

<img title="" src="./Assets/soc/rtlBlackbox.png" alt="" width="211">

<img title="" src="./Assets/soc/modelSimulation.png" alt="" width="696">

The fixed, dual Cortex A9 core CPU, and IO peripherals used for debugging, were configured:

![](./Assets/soc/socConfiguration.png)

and connected with the custom LED peripheral controller to form the complete hardware platform:

![](./Assets/soc/socBlockDiagram.png)

After the platform was completed, the application (software) which runs on the fixed CPU was written. It is in charge of configuring fixed peripherals and system components and it communicates with the host, with the time-critical or resource-intensive tasks being offloaded to the FPGA:

```cpp
int main(){
    // UART init
    XUartPs_Config *Config;
    Config = XUartPs_LookupConfig(UART_DEVICE_ID);
    if (nullptr == Config)
        return XST_FAILURE;
    Status = XUartPs_CfgInitialize(&Uart_Ps, Config, Config‐>BaseAddress);

    // timer
    XScuTimer_Config *ConfigGtc;
    ConfigGtc = XScuTimer_LookupConfig(XPAR_XSCUTIMER_0_DEVICE_ID);
    Status = XScuTimer_CfgInitialize(&Gtc, ConfigGtc, ConfigGtc‐>BaseAddr);

    XScuTimer_EnableAutoReload(&Gtc); // <1>
    XScuTimer_LoadTimer(&Gtc, TIMER_LOAD_VALUE); // <1>
    XScuTimer_Start(&Gtc); // <1>

    ...

    // LEDs take care of by hadrware
    /* Without the help of FPGA, CPU would be responsible for managing the LEDs
    while(1){
        int k;
        // writing into pin via MASK_DATA_0_LSW
        //     <‐‐‐ ‐‐MASK‐ ‐‐‐‐> <‐‐‐ ‐‐DATA‐‐‐ ‐‐>
        // 0b 1111 1111 0111 1111 0000 0000 1000 0000 => 0xFF7F0080;
        *(volatile unsigned int *)(0xE000A000+0x00000000+0*0x8)=0xFF7F0080;
        for (k=0;k<N_Pause;k++);

        //     <‐‐‐ ‐‐MASK‐ ‐‐‐‐> <‐‐‐ ‐‐DATA‐‐‐ ‐‐>
        // 0b 1111 1111 0111 1111 0000 0000 0000 0000 => 0x FF7F 0000;
        *(volatile unsigned int *)(0xE000A000+0x00000000+0*0x8)=0xFF7F0000;
        for (k=0;k<N_Pause;k++);
    }
    */
}
```

Before the solution get's loaded to hardware, the bootloader was modified, since besides it usual responsibilities (initialization of instruction cache, stack pointers, interrupt system, MMU...), our system needed a few changes to the power and clock control circuits, and the control transfer to main().

<sup>[⌃ Go back to top ⌃](#contents)</sup>
