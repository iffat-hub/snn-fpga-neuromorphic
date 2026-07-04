`timescale 1ns / 1ps
//==============================================================================
// xadc_wrapper.v  —  Zybo Z7, Phase 1
//
// Wraps the Xilinx XADC Wizard IP.  Sequences through VAUX[6,7,14,15],
// reads each result via the DRP, and holds the latest 12-bit value per channel.
//
// ── CHANNEL ↔ JXADC PIN MAPPING ─────────────────────────────────────────────
//  JXADC pins 1 & 7   (N15 / N16) → VAUX[14] → adc_vaux14 → Sensor cell 0
//  JXADC pins 2 & 8   (L14 / L15) → VAUX[7]  → adc_vaux7  → Sensor cell 1
//  JXADC pins 3 & 9   (K16 / J16) → VAUX[15] → adc_vaux15 → Sensor cell 2
//  JXADC pins 4 & 10  (K14 / J14) → VAUX[6]  → adc_vaux6  → Sensor cell 3
//
// ── DRP TIMING (all signals in the same clock domain) ────────────────────────
//  Cycle T  : XADC asserts eoc_out; channel_out = completed channel X
//  Cycle T+1: den_in registered to 1; daddr_in = DRP address of X
//             XADC Wizard samples DEN=1 → initiates internal DRP read
//  Cycle T+2: drdy_out=1; do_out[15:4] = 12-bit result for channel X
//             We latch do_out[15:4] into the correct adc_vauxN register
//
//  With 4 channels at 1 MSPS each → 250 kSPS/channel → ~500 clock cycles
//  between consecutive EOC pulses at 125 MHz.  ch_latch is therefore stable
//  from EOC to DRDY with large margin; no concurrent-EOC+DRDY risk.
//
// ── DRP ADDRESS MAP (UG480 Table 3-4 / Table 3-6) ────────────────────────────
//  VAUX[N] status register address = 0x10 + N
//  CHANNEL_OUT encoding for VAUX[N] = 0x10 + N   (same value)
//  → daddr_in = {2'b00, channel_out} works directly for all auxiliary channels
//==============================================================================

module xadc_wrapper (
    input  wire        clk,           // 125 MHz system clock
    input  wire        rst_n,         // active-low synchronous reset

    // Differential analog inputs — wire straight through from top-level ports
    //input  wire        vauxp6,  vauxn6,
    input  wire        vauxp7,  vauxn7,
    input  wire        vauxp14, vauxn14,
    //input  wire        vauxp15, vauxn15,

    // Latched 12-bit ADC results (DO[15:4] from XADC — MSB-first, left-justified)
    // Stable between conversions; updated once per channel per sequence pass.
    //(* mark_debug = "true" *) output reg [11:0] adc_vaux6,
    (* mark_debug = "true" *) output reg [11:0] adc_vaux7,
    (* mark_debug = "true" *) output reg [11:0] adc_vaux14
    //(* mark_debug = "true" *) output reg [11:0] adc_vaux15
  );

    //--------------------------------------------------------------------------
    // Signals from the XADC Wizard
    //--------------------------------------------------------------------------
    (* mark_debug = "true" *) wire [15:0] do_out;
    (* mark_debug = "true" *) wire        drdy_out;
    (* mark_debug = "true" *) wire [4:0]  channel_out;
    (* mark_debug = "true" *) wire        eoc_out;

    //--------------------------------------------------------------------------
    // DRP control registers
    //--------------------------------------------------------------------------
    reg [6:0] daddr_in;   // DRP address sent with DEN
    reg       den_in;     // DRP enable — 1-cycle pulse, registered
    reg [4:0] ch_latch;   // channel_out captured at EOC; used when DRDY fires

    //--------------------------------------------------------------------------
    // DRP read state machine
    //--------------------------------------------------------------------------
    always @(posedge clk) begin
        // Default: no DRP read.  Overridden to 1 when EOC fires (see below).
        // Because this is a non-blocking assignment and comes first, the
        // "if (eoc_out)" branch below wins when both are evaluated in the
        // same cycle — standard Verilog default-then-override pattern.
        den_in <= 1'b0;

        if (!rst_n) begin
            daddr_in   <= 7'h00;
            ch_latch   <= 5'h00;
            //adc_vaux6  <= 12'h000;
            adc_vaux7  <= 12'h000;
            adc_vaux14 <= 12'h000;
            //adc_vaux15 <= 12'h000;

        end else begin

            // ── EOC: latch channel, kick off a DRP read ──────────────────────
            // den_in goes to 1 at the END of this cycle (registered output),
            // so the Wizard sees DEN=1 for exactly one cycle starting at T+1.
            if (eoc_out) begin
                ch_latch <= channel_out;
                daddr_in <= {2'b00, channel_out};  // VAUX[N] addr = 0x10 + N
                den_in   <= 1'b1;
            end

            // ── DRDY: store result in the appropriate register ────────────────
            // ch_latch still holds the channel from T (unchanged in 2 cycles).
            if (drdy_out) begin
                case (ch_latch)
                    //5'h16: adc_vaux6  <= do_out[15:4];  // VAUX[6]
                    5'h17: adc_vaux7  <= do_out[15:4];  // VAUX[7]
                    5'h1E: adc_vaux14 <= do_out[15:4];  // VAUX[14]
                    //5'h1F: adc_vaux15 <= do_out[15:4];  // VAUX[15]
                    default: ;  // calibration channel or other built-in — ignore
                endcase
            end

        end
    end

    //--------------------------------------------------------------------------
    // XADC Wizard IP instantiation
    // Port names match the Wizard's generated wrapper exactly.
    // If Vivado complains about a missing port, re-check that the channel is
    // enabled in the IP configuration (Step 6 above).
    //--------------------------------------------------------------------------
    xadc_wiz_0 xadc_inst (
        .dclk_in     (clk),
        .reset_in    (~rst_n),      // Wizard reset is active-HIGH

        // Auxiliary analog inputs
        //.vauxp6      (vauxp6),   .vauxn6  (vauxn6),
        .vauxp7      (vauxp7),   .vauxn7  (vauxn7),
        .vauxp14     (vauxp14),  .vauxn14 (vauxn14),
        //.vauxp15     (vauxp15),  .vauxn15 (vauxn15),

        // DRP — read only; writes permanently disabled
        .daddr_in    (daddr_in),
        .den_in      (den_in),
        .dwe_in      (1'b0),
        .di_in       (16'h0000),
        .do_out      (do_out),
        .drdy_out    (drdy_out),

        // Status
        .channel_out (channel_out),
        .eoc_out     (eoc_out),
        .eos_out     (),            // end-of-sequence — unused
        .busy_out    (),            // unused
        .alarm_out     (),            // alarm bus [7:0] — unused
        .ot_out      (),            // over-temperature — unused

        // Dedicated VP/VN channel — not used on JXADC header; tie to 0
        .vp_in       (1'b0),
        .vn_in       (1'b0)
    );

endmodule