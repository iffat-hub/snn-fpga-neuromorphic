`timescale 1ns / 1ps

module LIF_neuron #(
    parameter integer WIDTH  = 13,
    parameter integer Q      = 7,

    // SIGNED fixed-point parameters
    parameter signed [WIDTH-1:0] VTH       = 13'sd500,  //=20.04
    parameter signed [WIDTH-1:0] MAX_VTH   = 13'sd4093, //=31.25 (Safely below 4095 overflow limit)
    parameter signed [WIDTH-1:0] VREST     = 13'sd0,    //=0.0
    parameter signed [WIDTH-1:0] alphaLEAK = 13'sd122,  //=0.953125
    parameter signed [WIDTH-1:0] decayTH   = 13'sd125,  //=0.977
    parameter signed [WIDTH-1:0] boostTH   = 13'sd256,  //=2 (so that ISI increases by ~2x) 
    parameter integer DECAY_PRESCALER      = 32
)(
    input  wire                         clk,
    input  wire                         rst_n,
    input  wire                         slow_tick,   // 1-cycle pulse every ~1ms; gates threshold decay only
    input  wire signed [WIDTH-1:0]      syn_input,

    output reg                          spike_out,
    output reg  signed [WIDTH-1:0]      Vmembrane,
    output reg  signed [WIDTH-1:0]      Vthreshold
);

    // =========================================
    // Combinational multipliers (FIX)
    // =========================================
    wire signed [2*WIDTH-1:0] Vm_scaled;
    wire signed [2*WIDTH-1:0] Vt_decayed;
    wire signed [2*WIDTH-1:0] Vt_boosted;

    assign Vm_scaled = ( {13'b0, Vmembrane} + {13'b0, syn_input} ) * {13'b0, alphaLEAK};
    assign Vt_decayed = Vthreshold * decayTH;
    assign Vt_boosted = Vthreshold * boostTH;

    // =========================================
    // Combinational next-state logic
    // =========================================
    wire signed [WIDTH-1:0] Vm_rounded;
    wire signed [WIDTH-1:0] Vm_next;
    wire signed [WIDTH-1:0] Vt_raw;
    wire signed [WIDTH-1:0] Vt_decayed_next;   //Vth after decay, min=VTH
    
    wire signed [WIDTH-1:0] Vt_boosted_next;
    wire signed [2*WIDTH-1:0] Vt_boosted_raw;  // Intermediate wire for overflow checking

    // Fixed-point rounding + shift
    assign Vm_rounded  = Vm_scaled + (1 <<< (Q-1)) >>> Q ; 
    assign Vm_next = (Vm_rounded < 0) ? 0 : Vm_rounded;           

    assign Vt_raw  = Vt_decayed + (1 <<< (Q-1)) >>> Q;
    assign Vt_decayed_next = (Vt_raw < VTH) ? VTH : Vt_raw;        

    // BOOST CLAMPING LOGIC (Prevents wrapping past 4095 to negative numbers)
    assign Vt_boosted_raw = (Vt_boosted + (1 <<< (Q-1))) >>> Q;
    assign Vt_boosted_next = (Vt_boosted_raw > MAX_VTH) ? MAX_VTH : Vt_boosted_raw[WIDTH-1:0]; 

    // =========================================
    // Sequential state update
    // =========================================
    reg [7:0] decay_cnt;
    
    always @(posedge clk) begin  
        if (!rst_n) begin
            Vmembrane  <= VREST;
            Vthreshold <= VTH;
            spike_out  <= 1'b0;
            decay_cnt  <= 8'd0;
        end
        else begin
            if (slow_tick) begin
                if (Vm_next >= Vthreshold) begin
                    spike_out  <= 1'b1;
                    Vmembrane  <= VREST;             // reset membrane
                    Vthreshold <= Vt_boosted_next;   // boost immediately (multiplicative)
                    decay_cnt  <= 8'd0;              // reset decay count on spike
                end
                else begin
                    spike_out  <= 1'b0;
                    Vmembrane  <= Vm_next;           // integrate on slow tick
                    
                    if (decay_cnt >= DECAY_PRESCALER - 1) begin
                        decay_cnt  <= 8'd0;
                        Vthreshold <= Vt_decayed_next;   // decay on slow tick
                    end
                    else begin
                        decay_cnt  <= decay_cnt + 1'b1;
                    end
                end
            end
            else begin
                // Keeps the spike_out pulse exactly 1 clock cycle wide (20 ns)
                spike_out  <= 1'b0; 
            end
        end
    end
endmodule

//notes: no refractory period here
//       integrate then leak (not leak then integrate)
//       slow_tick gates threshold decay and Vm integration, spike boost.
//       slow_tick should be driven by a shared 16-bit prescaler in snn_top.v (period = 50,000 cycles @ 50MHz = 1ms)
//       threshold halving time ≈ 30ms with decayTH=125 and slow_tick every 1ms