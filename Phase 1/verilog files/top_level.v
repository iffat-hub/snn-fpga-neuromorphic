`timescale 1ns / 1ps
//==============================================================================
// snn_top.v  —  Phase 1 top level  (Zybo Z7, Zynq 7020)
//
// Full data path:
//
//   JXADC analog input (2 differential pairs, 1 per MXene sensor cell)
//     └─► XADC Wizard  (sequential mode, 4 ch)          [xadc_wrapper.v]
//           └─► 12-bit ADC result, bits [11:6] extracted → Q6.7 syn_input (0–63)
//                 └─► LIF neuron  ×4                      [LIF_neuron.v]
//                       └─► spike_out  →  20 ms LED stretcher  →  LD0–LD3
//
// ── SCALING RATIONALE ────────────────────────────────────────────────────────
//  XADC range  : 0 – 4095  (maps to 0 – 1 V differential on JXADC)
//  Scaling     : take adc[11:6]  →  raw integer 0–63  →  13-bit signed Q6.7
//                (this places the value in the integer portion of Q6.7)
//  Firing onset: steady-state Vmem ≈ syn_input × αleak/(1−αleak)
//                  = syn_input × 0.953/0.047 ≈ syn_input × 20.3
//                For Vmem_ss ≥ VTH=128: syn_input ≥ 7
//                  → adc[11:6] ≥ 7  → XADC ≥ 448  → sensor ≥ ~109 mV
//  At full pressure (XADC ≈ 4095, syn_input=63): fires every ~3 cycles → LED on
//  At no touch (XADC ≈ 0, syn_input=0): Vmem decays to 0 → LED off
//
// ── RESET ────────────────────────────────────────────────────────────────────
//  BTN0 on Zybo Z7 is normally LOW, goes HIGH when pressed.
//  We invert it and pass through a 2-FF synchroniser to generate rst_n.
//  Press BTN0 to reset all neurons and counters.
//
// ── ILA DEBUG TIPS ───────────────────────────────────────────────────────────
//  Signals marked (* mark_debug = "true" *) are pre-flagged for ILA insertion.
//  To also probe Vmembrane / Vthreshold inside LIF_neuron.v, add the attribute
//  to those output-reg declarations in LIF_neuron.v, then re-run synthesis.
//  Useful ILA trigger: spike_out[N] rising edge → capture Vmembrane trace.
//==============================================================================

module snn_top (
    input  wire        orig_clk,          // 125 MHz — pin K17 on Zybo Z7

    input  wire        btn_rst,      // BTN0 (K18): HIGH when pressed → reset

    // JXADC differential analog inputs (1 Vpp max — use external pot divider)
    input  wire        vauxp14, vauxn14,   // Sensor cell 0&2: JXADC pins 1 & 7
    input  wire        vauxp7,  vauxn7,    // Sensor cell 1&3: JXADC pins 2 & 8
    

    output wire [3:0]  led ,              // LD0–LD3 - led_onboard (Driving the 4 actual green LEDs on the board)
    //(* mark_debug = "true" *) output wire [3:0] spike_out,

    output wire [3:0]  led_pmod,       // Driving the PMOD JB Top Row pins for your scope


    //for 2x2
    output reg col1,
    output reg col2
);
    (* mark_debug = "true" *) wire [3:0] spike_out;
// 1. Create a wire to carry our new slowed-down clock
    wire clk;

    // 2. Instantiate the Clocking Wizard
    clk_wiz_0 clock_scaler (
        .clk_in1  (orig_clk),        // Pass the raw 125 MHz hardware clock in
        .clk_out1 (clk)   // Pull the crisp, timed 50 MHz clock out
    );
    //==========================================================================
    // 0.  Reset synchroniser
    //     BTN0 is asynchronous to clk.  Two-FF synchroniser prevents
    //     metastability from propagating into the synchronous design.
    //     rst_n = 0 (active) while button is held; 1 = normal operation.
    //==========================================================================
    reg rst_ff1, rst_ff2;

    always @(posedge clk) begin
        rst_ff1 <= ~btn_rst;   // invert: button HIGH = reset LOW
        rst_ff2 <= rst_ff1;
    end

    wire rst_n = rst_ff2;
    //==========================================================================
    // Prescaler → slow_tick
    // 50,000 cycles @ 50MHz = 1ms per tick; threshold halving time ≈ 30ms
    //==========================================================================
    reg  [15:0] prescaler;
    (* mark_debug = "true" *) wire        slow_tick;
    
    assign slow_tick = (prescaler == 16'd0);
    
    always @(posedge clk) begin
        if (!rst_n)
            prescaler <= 16'd0;
        else if (prescaler == 16'd49_999)
            prescaler <= 16'd0;
        else
            prescaler <= prescaler + 1'b1;
    end
    //==========================================================================
    // 1.  XADC wrapper  →  four 12-bit ADC results
    //==========================================================================
    wire [11:0] adc_ch0;   // VAUX[14] → row1; Sensor cell 0&2
    wire [11:0] adc_ch1;   // VAUX[7]  →row2;  Sensor cell 1&3
   

    xadc_wrapper u_xadc (
        .clk      (clk),
        .rst_n    (rst_n),

        .vauxp7   (vauxp7),  .vauxn7   (vauxn7),
        .vauxp14  (vauxp14), .vauxn14  (vauxn14),

        // Note the cross-mapping here: adc_vauxN output → channel's logical index
        .adc_vaux14 (adc_ch0),
        .adc_vaux7  (adc_ch1)
    );
//==========================================================================
    // Matrix Column Scanning State Machine (Runs on 50 MHz clk)
    //==========================================================================
    
    localparam CLK_DIV_MAX = 50000; // 50,000,000 Hz / 50,000 = 1,000 Hz (1ms per column)
    
    reg [15:0] clk_counter = 0;
    reg col_state = 0; // 0 = Column 1 Active, 1 = Column 2 Active

    always @(posedge clk) begin
        if (!rst_n) begin
            clk_counter <= 0;
            col_state   <= 0;
        end else begin
            if (clk_counter >= CLK_DIV_MAX - 1) begin
                clk_counter <= 0;
                col_state   <= ~col_state;
            end else begin
                clk_counter <= clk_counter + 1;
            end
        end
    end

    // Drive columns with Active-Low Crosstalk Protection
    always @(*) begin
        if (col_state == 1'b0) begin
            col1 = 1'b1; // Activate Col 1
            col2 = 1'b0; // Ground Col 2
        end else begin
            col1 = 1'b0; // Ground Col 1
            col2 = 1'b1; // Activate Col 2
        end
    end

    //==========================================================================
    // 2. Demultiplex & Scale ADC result → Q6.7 syn_input
    //
    //     Take top 6 bits of the 12-bit XADC result (adc[11:6]). (we're scaling down from 0–4095 to 0–63))
    //     Pad with 7 zeros on the left → 13-bit signed value 0–63.   
    //     Bit 12 (sign) is always 0 → always a positive Q6.7 number. ✓ (so no inhibitory inputs possible in this phase)
    //
    //     {7'b0, adc[11:6]} bit layout:
    //       [12]   = 0  (sign — positive)
    //       [11:7] = 00000  (upper integer bits — zero)
    //       [5:0]  = adc[11:6]  (lower integer bits — 0–63)
    //       [6]    = 0  (MSB of fractional part)
    //     So the Q6.7 real value = raw_int / 128, range 0 to 63/128 ≈ 0.49
    //==========================================================================
    
    // Wire up only TWO physical channels from your xadc_wrapper
    wire [11:0] adc_row1 = adc_ch0; // Map to physical Row 1 (VAUX14)
    wire [11:0] adc_row2 = adc_ch1; // Map to physical Row 2 (VAUX7)

    // Latched synaptic input registers for the 4 neurons
    reg [12:0] syn_in0, syn_in1, syn_in2, syn_in3;

    always @(posedge clk) begin
        if (!rst_n) begin
            syn_in0 <= 13'sd0;
            syn_in1 <= 13'sd0;
            syn_in2 <= 13'sd0;
            syn_in3 <= 13'sd0;
        end else begin
            if (col_state == 1'b0) begin
                // Column 1 is active: Update Sensor 0 and Sensor 2
                syn_in0 <= {7'b0, adc_row1[11:6] }; // (Col 1, Row 1)
                syn_in2 <= {7'b0, adc_row2[11:6] }; // (Col 1, Row 2)
            end else begin
                // Column 2 is active: Update Sensor 1 and Sensor 3
                syn_in1 <= {7'b0, adc_row1[11:6] }; // (Col 2, Row 1)
                syn_in3 <= {7'b0, adc_row2[11:6] }; // (Col 2, Row 2)
            end
        end
    end
    
    //==========================================================================
    // 3.  4× LIF neurons  (Phase 1 RTL — no CE pin needed; all run continuously)
    //==========================================================================
    localparam integer DECAY_PRESCALER = 32;

    (* mark_debug = "true", keep = "true" *) wire signed [12:0] Vth0, Vth1, Vth2, Vth3;
    (* mark_debug = "true", keep = "true" *) wire signed [12:0] Vmem0, Vmem1, Vmem2, Vmem3;
    (* mark_debug = "true", keep = "true" *) wire signed [12:0] syn_in0, syn_in1, syn_in2, syn_in3;

    LIF_neuron #(
        .DECAY_PRESCALER (DECAY_PRESCALER)
    ) lif0 (
        .clk        (clk),
        .rst_n      (rst_n),
        .syn_input  (syn_in0),
        .slow_tick  (slow_tick),
        .spike_out  (spike_out[0]),
        .Vmembrane  (Vmem0),       // leave open here; add mark_debug inside
        .Vthreshold (Vth0)        // LIF_neuron.v if you want to probe via ILA
    );

    LIF_neuron #(
        .DECAY_PRESCALER (DECAY_PRESCALER)
    ) lif1 (
        .clk        (clk),
        .rst_n      (rst_n),
        .syn_input  (syn_in1),
        .slow_tick  (slow_tick),
        .spike_out  (spike_out[1]),
        .Vmembrane  (Vmem1),
        .Vthreshold (Vth1)
    );

    LIF_neuron #(
        .DECAY_PRESCALER (DECAY_PRESCALER)
    ) lif2 (
        .clk        (clk),
        .rst_n      (rst_n),
        .syn_input  (syn_in2),
        .slow_tick  (slow_tick),
        .spike_out  (spike_out[2]),
        .Vmembrane  (Vmem2),
        .Vthreshold (Vth2)
    );

    LIF_neuron #(
        .DECAY_PRESCALER (DECAY_PRESCALER)
    ) lif3 (
        .clk        (clk),
        .rst_n      (rst_n),
        .syn_input  (syn_in3),
        .slow_tick  (slow_tick),
        .spike_out  (spike_out[3]),
        .Vmembrane  (Vmem3),
        .Vthreshold (Vth3)
    );

    // Direct spike → LED (firing rate >> 60 Hz, appears solid to eye)
    //assign led = spike_out;  // direct connection: spike_out → LED (no stretcher in this phase)
    
    //==========================================================================
    // 4.  Spike stretcher  →  LEDs
    //
    //     spike_out is a 1-cycle pulse (8 ns at 125 MHz) - invisible to the eye.
    //     For each channel, a 23-bit countdown counter is loaded with
    //     STRETCH_CYCS on every spike.  LED stays HIGH until the counter
    //     reaches 0.  A new spike resets the counter, so a sustained press
    //     keeps the LED on continuously. rn: 20ns --> 7ms
    //==========================================================================
    localparam CLK_FREQ_HZ  = 50_000_000;
    localparam LED_HOLD_MS  = 4;
    // 125_000_000 / 1000 * 50 = 6_250_000 - fits in 23 bits (max 8_388_607)
    localparam [22:0] STRETCH_CYCS = (CLK_FREQ_HZ / 1000) * LED_HOLD_MS;
 
    reg [22:0] sc0, sc1, sc2, sc3;
    (* mark_debug = "true" *) reg [3:0] led_r;
 
    always @(posedge clk) begin
        if (!rst_n) begin
            sc0 <= 23'd0;  sc1 <= 23'd0;  sc2 <= 23'd0;  sc3 <= 23'd0;
            led_r <= 4'b0000;
        end else begin
 
            // ── Channel 0 ──────────────────────────────────────────────────
            if (spike_out[0]) begin
                sc0      <= STRETCH_CYCS - 23'd1;
                led_r[0] <= 1'b1;
            end else if (sc0 != 23'd0) begin
                sc0      <= sc0 - 23'd1;
                led_r[0] <= 1'b1;
            end else begin
                led_r[0] <= 1'b0;
            end
 
            // ── Channel 1 ──────────────────────────────────────────────────
            if (spike_out[1]) begin
                sc1      <= STRETCH_CYCS - 23'd1;
                led_r[1] <= 1'b1;
            end else if (sc1 != 23'd0) begin
                sc1      <= sc1 - 23'd1;
                led_r[1] <= 1'b1;
            end else begin
                led_r[1] <= 1'b0;
            end
 
            // ── Channel 2 ──────────────────────────────────────────────────
            if (spike_out[2]) begin
                sc2      <= STRETCH_CYCS - 23'd1;
                led_r[2] <= 1'b1;
            end else if (sc2 != 23'd0) begin
                sc2      <= sc2 - 23'd1;
                led_r[2] <= 1'b1;
            end else begin
                led_r[2] <= 1'b0;
            end
 
            // ── Channel 3 ──────────────────────────────────────────────────
            if (spike_out[3]) begin
                sc3      <= STRETCH_CYCS - 23'd1;
                led_r[3] <= 1'b1;
            end else if (sc3 != 23'd0) begin
                sc3      <= sc3 - 23'd1;
                led_r[3] <= 1'b1;
            end else begin
                led_r[3] <= 1'b0;
            end
 
        end
    end
 
    assign led = led_r;
    assign led_pmod = led;


// spike_counter to calc ISI
reg [15:0] spike_counter;
(* mark_debug = "true" *) wire [15:0] spike_count_probe = spike_counter;

always @(posedge clk) begin
    if (!rst_n) spike_counter <= 0;
    else if (spike_out[0]) spike_counter <= spike_counter + 1;
end   
 
endmodule
