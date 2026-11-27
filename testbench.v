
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

    wire [17:0] sim_limit;

    assign sim_limit = (dut.AF.setting + 18'd1) * 18'd100 - 18'd1;

    initial begin
        force dut.AF.limit = sim_limit;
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

        // Reset
        #100;
        KEY = 4'b1111;

        // IDLE: no sound, HEX displays blank
        #50000;

        // C4: attack, decay and sustain
        SW = 8'b00000001;
        #6000000;

        // C5: restart waveform and ADSR envelope
        SW = 8'b10000000;
        #4000000;

        // Multiple switches: C5 retains priority
        SW = 8'b10010001;
        #2000000;

        // Release: amplitude decreases to zero
        SW = 8'b00000000;
        #3000000;

        // Select decay
        press_key(0);

        // Increase decay from 3 to 4
        press_key(1);

        // Decrease decay from 4 to 2
        press_key(2);
        press_key(2);

        // Select sustain
        press_key(0);

        // E4 with updated decay setting
        SW = 8'b00000100;
        #3000000;

        // Release E4
        SW = 8'b00000000;
        #2000000;

        release dut.AF.limit;

        $stop;

    end

endmodule
