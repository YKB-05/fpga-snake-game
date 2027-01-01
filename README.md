# Interactive Snake on the µBee RISC-V SoC

A tabletop arcade machine modeled in Vivado XSim for an embedded systems course. A 20 MHz µBee processor executes RISC-V assembly game logic, with custom Verilog peripherals and a C++ DPI-C window for interactive input, display and audio.

[Watch the project demonstration (Google Drive)](https://drive.google.com/file/d/1Bp7TeFjSaXGC_oqXNYabmb-K_WRxz_gE/view?usp=sharing)

## Architecture
- RV32IM assembly: movement, collisions, body growth, score, timed bonus apples and score-dependent movement speed.
- Button controller: synchronized/debounced inputs with a four-entry FIFO and GPIO acknowledgement.
- Display interface: firmware-controlled frame updates via GPIO.
- Audio controller: PWM sound output.
- C++ DPI-C simulation interface: live keyboard input, visual game board and sound.
- XSim testbenches for peripherals and full-system behavior.

This is an interactive **simulation** of the FPGA-targeted design; no physical-board deployment is claimed.

## Controls
| Key | Action |
|---|---|
| Arrow keys | Direction / start |
| Esc | Pause / resume |
| Hold Esc | Return to menu |
| R | Restart |

## Run
Requires Windows, Vivado 2025.2 and the course-provided µBee SoC IP. Obtain that IP separately and place it at `IP/uBee_soc/` with its original `component.xml`. Start a fresh Vivado Tcl session. From this repository, run:

```tcl
source Simulation_Interface/Run_Snake.tcl
```

For automated self-test, set `snake_mode` to `selftest` before sourcing. The script creates a generated project, loads the submitted memory images and launches XSim. The independent RTL, assembly and testbench sources are included. Use `firmware/final_build.ps1` with your RISC-V GCC toolchain to rebuild memory images.

## Repository layout
- `RTL_files/` — custom button, display and audio RTL, block design, wrapper and testbenches
- `firmware/` — RISC-V assembly, linker script and firmware build script
- `Compiled_Assembly_Files/` — submitted IMEM/DMEM images
- `Simulation_Interface/` — C++ DPI-C and Vivado launcher
- `docs/` — [final project report](docs/Snake_Project_Report_Public.pdf) and supporting figures

The course-provided µBee SoC is an external dependency; the custom peripherals, game firmware and simulation integration are the focus of this project.
