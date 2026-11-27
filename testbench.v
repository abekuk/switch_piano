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

    // Simulation only: each ADSR step takes (setting + 1) * 100 clocks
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

    task press_up_down;
        begin
            KEY[2:1] = 2'b00;
            #200;
            KEY[2:1] = 2'b11;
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

        // IDLE: no sound, HEX blank
        #50000;

        // C4 held: attack to 255, decay to 170, sustain
        SW = 8'b00000001;
        #4000000;

        // C5: waveform and envelope restart
        SW = 8'b10000000;
        #3000000;

        // C5 + G4 + C4: C5 keeps priority, no restart
        SW = 8'b10010001;
        #1000000;

        // All off: release to 0, then IDLE
        SW = 8'b00000000;
        #2500000;

        // D4 tapped: attack cut short, goes straight to release
        SW = 8'b00000010;
        #500000;
        SW = 8'b00000000;
        #400000;

        // D4 pressed again during release: restarts attack
        SW = 8'b00000010;
        #2500000;
        SW = 8'b00000000;
        #2000000;

        // Attack 2 -> 3
        press_key(1);

        // Select decay, 3 -> 0 (stops at 0)
        press_key(0);
        press_key(2);
        press_key(2);
        press_key(2);
        press_key(2);

        // Select sustain, KEY1 and KEY2 together: no change
        press_key(0);
        press_up_down;

        // Sustain 10 -> 5
        press_key(2);
        press_key(2);
        press_key(2);
        press_key(2);
        press_key(2);

        // Select release, 4 -> 2
        press_key(0);
        press_key(2);
        press_key(2);

        // Selection wraps back to attack
        press_key(0);

        // E4 with new settings: slower attack, fast decay to 85
        SW = 8'b00000100;
        #3000000;

        // Shorter release
        SW = 8'b00000000;
        #1000000;

        // A4 held, then reset (KEY3) mid-note: settings back to default
        SW = 8'b00100000;
        #1000000;
        KEY[3] = 0;
        #100;
        KEY[3] = 1;
        #2000000;

        SW = 8'b00000000;
        #2500000;

        $stop;

    end

endmodule
