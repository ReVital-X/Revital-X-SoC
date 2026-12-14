# Revital-X-SoC — RTL & Lint-Clean Chip Top (`SoC`)

Chip-level SystemVerilog RTL for **Revital-X-SoC**, targeting **TSMC 28nm** (`TPHN28HPCPGV18` 1.8 V IO pad ring, 0.9 V core logic, and TSMC 28nm ROM/SRAM hard macros).

---

## Directory Structure

| Directory | Contents |
| :--- | :--- |
| `SoC/` | Chip-level pad ring (`iopads.sv`), SoC integration (`soc_top_axi_lite_apb.sv`), and address map (`addr_map_pkg.sv`) |
| `core/rtl/` | **CoreRV** (`RV32IM + Zicsr`) pipeline, CSR unit, interrupt controller, `Memory_Ctrl`, `LSU_RVX`, and TSMC ROM/SRAM wrappers (`instr_ram.sv`, `data_ram.sv`) |
| `bridge/` | OBI-to-AXI4-Lite protocol bridge (`core2axi_lite.sv`, `corerv_axi_lite_top.sv`) |
| `bus/axi_lite/` | AXI4-Lite-to-APB4 interconnect (`axi_lite_to_apb.sv`, `axi_intf.sv`, `axi_pkg.sv`, `peripherals_pkg.sv`) |
| `bus/common_cells/` | Address decoder, round-robin arbiter, FIFOs, and spill registers |
| `peripherals/` | APB4 peripherals: `gpio`, `uart`, `spi`, `i2c`, `timer`, and `interrupt` |
| `flist/` | Ordered RTL source file list (`rtl.f`) |

---

## Chip Top & Pad Ring (`iopads.sv`)

`iopads` wraps `soc_top_axi_lite_apb` in a **44-pad** TSMC 28nm `TPHN28HPCPGV18` pad ring (**28 signal pads + 16 power/ground pads**, 11 per side, `20 µm × 110 µm`):

- **TOP (`_V_G`, unrotated):** `G0 G1 CVSS CVDD IOVSS CLK IOVDD RST G2 G3 G4`
- **RIGHT (`_H_G`, R90-capable):** `G5 G6 G7 IOVSS IOVDD G8 G9 CVSS CVDD G10 G11`
- **BOTTOM (`_V_G`, unrotated):** `G12 CVDD CVSS IOVSS SCK CS IO0 IO1 IOVDD IO2 IO3`
- **LEFT (`_H_G`, R90-capable):** `TX RX G13 SDA IOVSS SCL POC CVSS CVDD G14 G15`

*Note: Supply pad power/ground connections (`VDD`, `VSS`, `VDDPST`, `VSSPST`) are left open in `iopads.sv` and connected physically by the Place-and-Route flow via LEF PG pins and global net connection.*

---

## Memory Macros (TSMC 28nm)

- **Boot ROM (`instr_ram.sv`):** `TS3N28HPCPA1024X32M8FBS` (1024 × 32-bit)
- **Instruction & Data SRAM (`instr_ram.sv`, `data_ram.sv`):** `TS1N28HPCPHVTB8192X32M4SWBASO` (8192 × 32-bit)

---

## SpyGlass RTL Lint Signoff

- **Tool & Goal:** Synopsys `SpyGlass_vU-2023.03-SP2` — `GuideWare/2023.03/block/rtl_handoff` (`lint/lint_rtl`)
- **Top Module:** `iopads`
- **Result:** **0 Fatals, 0 Errors** (100 benign/waivable warnings, 15 info notices)

### RTL Fixes Applied During Lint
- **`spi_master_apb_if.sv` & `apb_uart_sv.sv`:** Added combinational defaults (`PRDATA = 32'h0`, `fifo_tx_data = 8'h0`) to eliminate inferred latches.
- **`Pipelined_M.sv`:** Widened CLA carry wires (`cx`, `cy`) from 1-bit scalars to `[3:0]` to resolve multi-driven net errors (`W415`).
- **`soc_top_axi_lite_apb.sv`:** Added `gpio_padcfg_raw` bit-slicing (`[4*i]`) and `gpio_in_sync` wiring to resolve port width/connection mismatches (`W110`, `W287b`).
- **`instr_ram.sv` & `data_ram.sv`:** Aligned TSMC 28nm ROM/SRAM `A` and `AM` port widths (`10'b0` / `13'b0`).
- **`CoreRV.sv`:** Removed trailing comma in the `Stage1` parameter assignment list (`STX_VE_274`).
- **`iopads.sv`:** Verified `_V_G` (TOP/BOTTOM) and `_H_G` (LEFT/RIGHT) pad cell orientation against the TSMC 28nm LEF.

### Integration & Reset Note
`CoreRV` uses synchronous reset while the AXI4-Lite/APB4 interconnect and peripherals use asynchronous active-low reset from the shared `rst_n_i` pad. Keep `clk` running for multiple cycles while `rst_n_i` is asserted, and synchronize reset deassertion to `clk`.
