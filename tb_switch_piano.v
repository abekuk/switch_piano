`timescale 1ns/1ps

module tb_switch_piano;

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
    .FPGA_I2C_SDAT(FPGA_I2C_SDAT)
);

always #10 CLOCK_50 = ~CLOCK_50;

initial begin
    CLOCK_50 = 0;
    SW = 8'b00000000;
    KEY = 4'b1110;
    AUD_ADCDAT = 0;

    #100;
    KEY = 4'b1111;

    // No key pressed
    #1000;

    // C4
    SW = 8'b00000001;
    #4000000;

    // D4
    SW = 8'b00000010;
    #4000000;

    // E4
    SW = 8'b00000100;
    #4000000;

    // F4
    SW = 8'b00001000;
    #4000000;

    // G4
    SW = 8'b00010000;
    #4000000;

    // A4
    SW = 8'b00100000;
    #4000000;

    // B4
    SW = 8'b01000000;
    #4000000;

    // C5
    SW = 8'b10000000;
    #4000000;

    // Multiple keys pressed
    SW = 8'b10010001;
    #4000000;

    // No key pressed
    SW = 8'b00000000;
    #1000;

    $stop;
end

endmodule
