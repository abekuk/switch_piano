`timescale 1ns/1ps

module testbench;

reg CLOCK_50;
reg [7:0] SW;
reg [3:0] KEY;
reg AUD_ADCDAT;

wire AUD_BCLK;
wire AUD_ADCLRCK;
wire AUD_DACLRCK;
wire AUD_DACDAT;
wire AUD_XCK;
wire FPGA_I2C_SCLK;
wire FPGA_I2C_SDAT;

wire VGA_CLK, VGA_HS, VGA_VS;
wire VGA_BLANK_N, VGA_SYNC_N;
wire [7:0] VGA_R, VGA_G, VGA_B;

wire [6:0] HEX0, HEX1;

switch_piano dut (
    .CLOCK_50(CLOCK_50),
    .SW(SW),
    .KEY(KEY),
    .AUD_ADCDAT(AUD_ADCDAT),
    .AUD_BCLK(AUD_BCLK),
    .AUD_ADCLRCK(AUD_ADCLRCK),
    .AUD_DACLRCK(AUD_DACLRCK),
    .AUD_DACDAT(AUD_DACDAT),
    .AUD_XCK(AUD_XCK),
    .FPGA_I2C_SCLK(FPGA_I2C_SCLK),
    .FPGA_I2C_SDAT(FPGA_I2C_SDAT),
    .VGA_CLK(VGA_CLK),
    .VGA_HS(VGA_HS),
    .VGA_VS(VGA_VS),
    .VGA_BLANK_N(VGA_BLANK_N),
    .VGA_SYNC_N(VGA_SYNC_N),
    .VGA_R(VGA_R),
    .VGA_G(VGA_G),
    .VGA_B(VGA_B),
    .HEX0(HEX0),
    .HEX1(HEX1)
);

always #10 CLOCK_50 = ~CLOCK_50;

// Speed-ups for simulation only:
// ADSR ticks every 100 clocks (2 us) instead of every 12,500 (250 us)
reg [6:0] tick_count;
reg fast_tick;

always @(posedge CLOCK_50) begin
    if (tick_count == 7'd99) begin
        tick_count <= 0;
        fast_tick <= 1;
    end
    else begin
        tick_count <= tick_count + 1'b1;
        fast_tick <= 0;
    end
end

// Buttons are sampled every clock instead of every 500,000 (10 ms)
initial begin
    tick_count = 0;
    fast_tick = 0;
    force dut.adsr_tick = fast_tick;
    force dut.BC.count = 19'd499999;
end

task press_key;
    input integer k;
    begin
        KEY[k] = 0;
        #200;
        KEY[k] = 1;
        #200;
    end
endtask

initial begin
    CLOCK_50 = 0;
    SW = 8'b00000000;
    KEY = 4'b0111;
    AUD_ADCDAT = 0;

    // Reset (KEY3)
    #100;
    KEY = 4'b1111;

    // No key pressed: silent, HEX blank
    #50000;

    // C4: attack, decay, then sustain
    SW = 8'b00000001;
    #6000000;

    // Change to C5 while held: wave and envelope restart
    SW = 8'b10000000;
    #4000000;

    // Multiple keys pressed: still C5, no restart
    SW = 8'b10010001;
    #2000000;

    // All released: release fades to silence, HEX blank
    SW = 8'b00000000;
    #3000000;

    // KEY0 selects decay, KEY1 raises it to 4, KEY2 twice lowers it to 2
    press_key(0);
    press_key(1);
    press_key(2);
    press_key(2);

    // KEY0 selects sustain
    press_key(0);

    // E4 with the new decay setting
    SW = 8'b00000100;
    #3000000;

    // Release
    SW = 8'b00000000;
    #2000000;

    $stop;
end

endmodule
