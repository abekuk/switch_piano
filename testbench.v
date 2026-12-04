`timescale 1ns/1ps

module testbench;

    reg CLOCK_50;
    reg [7:0] SW;
    reg [3:0] KEY;
    reg AUD_ADCDAT;

    reg ps2_clk, ps2_dat;
    wire PS2_CLK, PS2_DAT;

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

    assign PS2_CLK = ps2_clk;
    assign PS2_DAT = ps2_dat;

    switch_piano dut (
        .CLOCK_50(CLOCK_50),
        .SW(SW),
        .KEY(KEY),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT),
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
        .HEX1(HEX1),
        .HEX0(HEX0)
    );

    always #10 CLOCK_50 = ~CLOCK_50;

    // Simulation only: each ADSR step takes (setting + 1) * 50 clocks
    genvar k;
    generate
        for (k = 0; k < 18; k = k + 1) begin : speed
            initial begin
                force dut.voices[k].NV_A.AF.limit =
                    (dut.voices[k].NV_A.AF.setting + 18'd1) * 18'd50 - 18'd1;
                force dut.voices[k].NV_B.AF.limit =
                    (dut.voices[k].NV_B.AF.setting + 18'd1) * 18'd50 - 18'd1;
            end
        end
    endgenerate

    // PS/2 keyboard scan codes
    parameter KEY_A = 8'h1C;   // C4
    parameter KEY_W = 8'h1D;   // C#4
    parameter KEY_S = 8'h1B;   // D4
    parameter KEY_E = 8'h24;   // D#4
    parameter KEY_D = 8'h23;   // E4
    parameter KEY_F = 8'h2B;   // F4
    parameter KEY_T = 8'h2C;   // F#4
    parameter KEY_G = 8'h34;   // G4
    parameter KEY_Y = 8'h35;   // G#4
    parameter KEY_H = 8'h33;   // A4
    parameter KEY_U = 8'h3C;   // A#4
    parameter KEY_J = 8'h3B;   // B4
    parameter KEY_K = 8'h42;   // C5
    parameter KEY_O = 8'h44;   // C#5
    parameter KEY_L = 8'h4B;   // D5
    parameter KEY_P = 8'h4D;   // D#5
    parameter KEY_SEMI = 8'h4C;   // E5
    parameter KEY_QUOTE = 8'h52;  // F5
    parameter KEY_Z = 8'h1A;   // not a note
    parameter KEY_UP = 8'h75;  // up arrow, sent as E0 75

    // Simulation only: PS/2 clock period of 4 us instead of about 80 us
    parameter PS2_HALF = 2000;

    reg [7:0] all_keys [0:17];
    integer n;

    // Sends one PS/2 frame: start, 8 data bits (LSB first), odd parity, stop
    task ps2_byte;
        input [7:0] data;
        reg [10:0] frame;
        integer b;
        begin
            frame = {1'b1, ~^data, data, 1'b0};
            for (b = 0; b < 11; b = b + 1) begin
                #(PS2_HALF / 2);
                ps2_dat = frame[b];
                #(PS2_HALF / 2);
                ps2_clk = 0;
                #(PS2_HALF);
                ps2_clk = 1;
            end
            #(PS2_HALF * 4);
        end
    endtask

    task key_down;
        input [7:0] code;
        ps2_byte(code);
    endtask

    task key_up;
        input [7:0] code;
        begin
            ps2_byte(8'hF0);
            ps2_byte(code);
        end
    endtask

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

        all_keys[0] = KEY_A;     all_keys[1] = KEY_W;
        all_keys[2] = KEY_S;     all_keys[3] = KEY_E;
        all_keys[4] = KEY_D;     all_keys[5] = KEY_F;
        all_keys[6] = KEY_T;     all_keys[7] = KEY_G;
        all_keys[8] = KEY_Y;     all_keys[9] = KEY_H;
        all_keys[10] = KEY_U;    all_keys[11] = KEY_J;
        all_keys[12] = KEY_K;    all_keys[13] = KEY_O;
        all_keys[14] = KEY_L;    all_keys[15] = KEY_P;
        all_keys[16] = KEY_SEMI; all_keys[17] = KEY_QUOTE;

        CLOCK_50 = 0;
        ps2_clk = 1;
        ps2_dat = 1;
        SW = 8'b00000011;          // A and B on, buttons edit A, normal octave
        KEY = 4'b0111;
        AUD_ADCDAT = 0;

        // Reset
        #100;
        KEY = 4'b1111;

        // IDLE: no notes, HEX shows 00
        #50000;

        // A (C4) held: attack, decay, sustain. HEX 01
        key_down(KEY_A);
        #1500000;

        // D (E4) added: only voice 4 starts, C4 keeps sustaining. HEX 02
        key_down(KEY_D);
        #600000;

        // Keyboard repeats the A make code while held: no restart
        key_down(KEY_A);
        #300000;

        // G (G4) added: three-note chord. HEX 03
        key_down(KEY_G);
        #600000;

        // A released: only C4 releases, E4 and G4 continue. HEX 02
        key_up(KEY_A);
        #600000;

        // D and G released: everything fades to silence. HEX 00
        key_up(KEY_D);
        key_up(KEY_G);
        #1200000;

        // Z and the up arrow (E0 75) are not notes: no change
        key_down(KEY_Z);
        key_up(KEY_Z);
        ps2_byte(8'hE0);
        ps2_byte(KEY_UP);
        ps2_byte(8'hE0);
        ps2_byte(8'hF0);
        ps2_byte(KEY_UP);
        #100000;

        // K (C5) with B muted (SW1 = 0): only A is heard
        SW[1] = 0;
        key_down(KEY_K);
        #1500000;

        // B on, A muted (SW0 = 0): only B is heard
        SW[1] = 1;
        SW[0] = 0;
        #800000;

        // Both on, B one octave up (SW3 = 1): B plays C6
        SW[0] = 1;
        SW[3] = 1;
        #1200000;

        // Back to normal octave, release K
        SW[3] = 0;
        key_up(KEY_K);
        #1200000;

        // Edit bank A (SW2 = 0): attack 2 -> 3
        press_key(1);

        // Select decay, 3 -> 0 (stops at 0)
        press_key(0);
        press_key(2);
        press_key(2);
        press_key(2);
        press_key(2);

        // Edit bank B (SW2 = 1): attack 2 -> 0, bank A unchanged
        SW[2] = 1;
        press_key(2);
        press_key(2);

        // Select sustain, KEY1 and KEY2 together: no change
        press_key(0);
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
        SW[2] = 0;

        // S (D4): A and B now have different envelopes
        key_down(KEY_S);
        #1500000;
        key_up(KEY_S);
        #1200000;

        // All 18 keys pressed: HEX 18, mixer adds every voice
        for (n = 0; n < 18; n = n + 1)
            key_down(all_keys[n]);
        #300000;

        // All 18 released: HEX back to 00
        for (n = 0; n < 18; n = n + 1)
            key_up(all_keys[n]);
        #1000000;

        // H (A4) held, then reset (KEY3): notes cleared, settings back to default
        key_down(KEY_H);
        #600000;
        KEY[3] = 0;
        #100;
        KEY[3] = 1;
        #300000;

        $stop;

    end

endmodule
