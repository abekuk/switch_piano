
module switch_piano (CLOCK_50, SW, KEY,
                     AUD_ADCDAT, AUD_BCLK, AUD_ADCLRCK,
                     AUD_DACLRCK, AUD_DACDAT, AUD_XCK,
                     FPGA_I2C_SCLK, FPGA_I2C_SDAT,
                     VGA_CLK, VGA_HS, VGA_VS,
                     VGA_BLANK_N, VGA_SYNC_N,
                     VGA_R, VGA_G, VGA_B,
                     HEX1, HEX0);

    input CLOCK_50;
    input [7:0] SW;
    input [3:0] KEY;

    input AUD_ADCDAT;
    inout AUD_BCLK;
    inout AUD_ADCLRCK;
    inout AUD_DACLRCK;
    output AUD_DACDAT;
    output AUD_XCK;
    output FPGA_I2C_SCLK;
    inout FPGA_I2C_SDAT;

    output VGA_CLK, VGA_HS, VGA_VS;
    output VGA_BLANK_N, VGA_SYNC_N;
    output [7:0] VGA_R, VGA_G, VGA_B;
    output [6:0] HEX1, HEX0;

    wire reset;
    wire valid, restart;

    wire [2:0] note, held_note;
    wire [16:0] limit, count;
    wire toggle, wave;

    wire [1:0] selected;
    wire [3:0] attack, decay, sustain, release_time;

    wire [7:0] level;
    wire [2:0] state;

    wire signed [31:0] amplitude;
    wire signed [31:0] audio_sample;

    wire sample_tick;
    wire audio_out_allowed;
    wire write_audio;

    assign reset = ~KEY[3];

    note_selector NS (SW, note, valid);

    note_register NR (CLOCK_50, reset, note, valid, held_note);

    note_detector ND (CLOCK_50, reset, note, valid, restart);

    note_rom ROM (held_note, limit);

    frequency_counter FC (CLOCK_50, reset, restart, toggle, count);

    frequency_comparator COMP (count, limit, toggle);

    t_flip_flop TFF (CLOCK_50, reset, restart, toggle, wave);

    adsr_control AC (CLOCK_50, reset, KEY[2:0], selected,
                     attack, decay, sustain, release_time);

    adsr_fsm AF (CLOCK_50, reset, valid, restart,
                 attack, decay, sustain, release_time,
                 level, state);

    assign amplitude = {5'b0, level, 19'b0};

    assign audio_sample = wave ? amplitude : -amplitude;

    audio_sync SYNC (CLOCK_50, reset, AUD_DACLRCK, sample_tick);

    assign write_audio = sample_tick & audio_out_allowed;

    vga_display VGA (CLOCK_50, reset, wave, level,
                     VGA_CLK, VGA_HS, VGA_VS,
                     VGA_BLANK_N, VGA_SYNC_N,
                     VGA_R, VGA_G, VGA_B);

    hex_display HD (note, valid, HEX1, HEX0);

    Audio_Controller audio (
        .CLOCK_50(CLOCK_50),
        .reset(reset),
        .clear_audio_in_memory(1'b0),
        .read_audio_in(1'b0),
        .clear_audio_out_memory(1'b0),
        .left_channel_audio_out(audio_sample),
        .right_channel_audio_out(audio_sample),
        .write_audio_out(write_audio),
        .audio_out_allowed(audio_out_allowed),
        .AUD_ADCDAT(AUD_ADCDAT),
        .AUD_BCLK(AUD_BCLK),
        .AUD_ADCLRCK(AUD_ADCLRCK),
        .AUD_DACLRCK(AUD_DACLRCK),
        .AUD_DACDAT(AUD_DACDAT),
        .AUD_XCK(AUD_XCK)
    );

    avconf audio_config (
        .CLOCK_50(CLOCK_50),
        .reset(reset),
        .FPGA_I2C_SCLK(FPGA_I2C_SCLK),
        .FPGA_I2C_SDAT(FPGA_I2C_SDAT)
    );

endmodule


module note_selector (SW, note, valid);

    input [7:0] SW;
    output reg [2:0] note;
    output valid;

    assign valid = |SW;

    always @(*)
        if (SW[7])
            note = 3'd7;
        else if (SW[6])
            note = 3'd6;
        else if (SW[5])
            note = 3'd5;
        else if (SW[4])
            note = 3'd4;
        else if (SW[3])
            note = 3'd3;
        else if (SW[2])
            note = 3'd2;
        else if (SW[1])
            note = 3'd1;
        else
            note = 3'd0;

endmodule


module note_register (clock, reset, note, valid, held_note);

    input clock, reset;
    input [2:0] note;
    input valid;

    output reg [2:0] held_note;

    always @(posedge clock)
        if (reset)
            held_note <= 0;
        else if (valid)
            held_note <= note;

endmodule


module note_detector (clock, reset, note, valid, restart);

    input clock, reset;
    input [2:0] note;
    input valid;
    output restart;

    reg [2:0] previous_note;
    reg previous_valid;

    always @(posedge clock)
        if (reset) begin
            previous_note <= 0;
            previous_valid <= 0;
        end
        else begin
            previous_note <= note;
            previous_valid <= valid;
        end

    assign restart = valid && (!previous_valid || note != previous_note);

endmodule


module note_rom (note, limit);

    input [2:0] note;
    output reg [16:0] limit;

    always @(*)
        case (note)
            3'd0: limit = 17'd95553;
            3'd1: limit = 17'd85132;
            3'd2: limit = 17'd75841;
            3'd3: limit = 17'd71585;
            3'd4: limit = 17'd63775;
            3'd5: limit = 17'd56817;
            3'd6: limit = 17'd50618;
            3'd7: limit = 17'd47778;
            default: limit = 17'd95553;
        endcase

endmodule


module frequency_counter (clock, reset, restart, toggle, count);

    input clock, reset, restart, toggle;
    output reg [16:0] count;

    always @(posedge clock)
        if (reset || restart || toggle)
            count <= 0;
        else
            count <= count + 1'b1;

endmodule


module frequency_comparator (count, limit, toggle);

    input [16:0] count;
    input [16:0] limit;
    output toggle;

    assign toggle = (count == limit);

endmodule


module t_flip_flop (clock, reset, restart, toggle, wave);

    input clock, reset, restart, toggle;
    output reg wave;

    always @(posedge clock)
        if (reset || restart)
            wave <= 0;
        else if (toggle)
            wave <= ~wave;

endmodule


module adsr_control (clock, reset, KEY, selected,
                     attack, decay, sustain, release_time);

    input clock, reset;
    input [2:0] KEY;

    output reg [1:0] selected;
    output reg [3:0] attack, decay, sustain, release_time;

    reg [2:0] key1, key2, previous;

    wire [2:0] press;
    wire up, down;

    always @(posedge clock)
        if (reset) begin
            key1 <= 3'b111;
            key2 <= 3'b111;
            previous <= 3'b111;
        end
        else begin
            key1 <= KEY;
            key2 <= key1;
            previous <= key2;
        end

    assign press = previous & ~key2;

    assign up = press[1] & ~press[2];

    assign down = press[2] & ~press[1];

    always @(posedge clock)
        if (reset) begin
            selected <= 0;
            attack <= 4'd2;
            decay <= 4'd3;
            sustain <= 4'd10;
            release_time <= 4'd4;
        end
        else if (press[0])
            selected <= selected + 1'b1;
        else begin
            case (selected)

                2'b00:
                    if (up && attack < 4'd15)
                        attack <= attack + 1'b1;
                    else if (down && attack > 0)
                        attack <= attack - 1'b1;

                2'b01:
                    if (up && decay < 4'd15)
                        decay <= decay + 1'b1;
                    else if (down && decay > 0)
                        decay <= decay - 1'b1;

                2'b10:
                    if (up && sustain < 4'd15)
                        sustain <= sustain + 1'b1;
                    else if (down && sustain > 0)
                        sustain <= sustain - 1'b1;

                2'b11:
                    if (up && release_time < 4'd15)
                        release_time <= release_time + 1'b1;
                    else if (down && release_time > 0)
                        release_time <= release_time - 1'b1;

            endcase
        end

endmodule


module adsr_fsm (clock, reset, valid, restart,
                 attack, decay, sustain, release_time,
                 level, state);

    input clock, reset, valid, restart;

    input [3:0] attack;
    input [3:0] decay;
    input [3:0] sustain;
    input [3:0] release_time;

    output reg [7:0] level;
    output reg [2:0] state;

    parameter IDLE    = 3'b000;
    parameter ATTACK  = 3'b001;
    parameter DECAY   = 3'b010;
    parameter SUSTAIN = 3'b011;
    parameter RELEASE = 3'b100;

    reg [17:0] count;
    reg [3:0] setting;

    wire [17:0] limit;
    wire [7:0] sustain_level;
    wire step;

    assign sustain_level = {sustain, sustain};

    always @(*)
        case (state)
            ATTACK:  setting = attack;
            DECAY:   setting = decay;
            RELEASE: setting = release_time;
            default: setting = 0;
        endcase

    assign limit = {setting, 14'b11111111111111};

    assign step = (count >= limit);

    always @(posedge clock)
        if (reset) begin
            state <= IDLE;
            level <= 0;
            count <= 0;
        end
        else if (restart) begin
            state <= ATTACK;
            level <= 0;
            count <= 0;
        end
        else begin
            case (state)

                IDLE: begin
                    level <= 0;
                    count <= 0;

                    if (valid)
                        state <= ATTACK;
                end

                ATTACK: begin
                    if (!valid) begin
                        state <= RELEASE;
                        count <= 0;
                    end
                    else if (level == 8'd255) begin
                        state <= DECAY;
                        count <= 0;
                    end
                    else if (step) begin
                        level <= level + 1'b1;
                        count <= 0;
                    end
                    else
                        count <= count + 1'b1;
                end

                DECAY: begin
                    if (!valid) begin
                        state <= RELEASE;
                        count <= 0;
                    end
                    else if (level <= sustain_level) begin
                        state <= SUSTAIN;
                        level <= sustain_level;
                        count <= 0;
                    end
                    else if (step) begin
                        level <= level - 1'b1;
                        count <= 0;
                    end
                    else
                        count <= count + 1'b1;
                end

                SUSTAIN: begin
                    count <= 0;

                    if (!valid)
                        state <= RELEASE;
                    else
                        level <= sustain_level;
                end

                RELEASE: begin
                    if (level == 0) begin
                        state <= IDLE;
                        count <= 0;
                    end
                    else if (step) begin
                        level <= level - 1'b1;
                        count <= 0;
                    end
                    else
                        count <= count + 1'b1;
                end

                default: begin
                    state <= IDLE;
                    level <= 0;
                    count <= 0;
                end

            endcase
        end

endmodule


module audio_sync (clock, reset, AUD_DACLRCK, sample_tick);

    input clock, reset, AUD_DACLRCK;
    output sample_tick;

    reg lrclk1, lrclk2, lrclk3;

    always @(posedge clock)
        if (reset) begin
            lrclk1 <= 0;
            lrclk2 <= 0;
            lrclk3 <= 0;
        end
        else begin
            lrclk1 <= AUD_DACLRCK;
            lrclk2 <= lrclk1;
            lrclk3 <= lrclk2;
        end

    assign sample_tick = lrclk2 & ~lrclk3;

endmodule


module vga_display (clock, reset, wave, level,
                    VGA_CLK, VGA_HS, VGA_VS,
                    VGA_BLANK_N, VGA_SYNC_N,
                    VGA_R, VGA_G, VGA_B);

    input clock, reset, wave;
    input [7:0] level;

    output reg VGA_CLK;
    output VGA_HS, VGA_VS;
    output VGA_BLANK_N, VGA_SYNC_N;
    output [7:0] VGA_R, VGA_G, VGA_B;

    reg [9:0] x, y;
    reg [11:0] sample_count;

    reg [8:0] history [0:159];
    reg [8:0] screen [0:159];

    wire [8:0] height;
    wire [8:0] sample_y;

    wire [7:0] column;
    wire [8:0] current_y, previous_y;

    wire draw;

    integer i, j;

    always @(posedge clock)
        if (reset)
            VGA_CLK <= 0;
        else
            VGA_CLK <= ~VGA_CLK;

    always @(posedge clock)
        if (reset) begin
            x <= 0;
            y <= 0;
        end
        else if (VGA_CLK) begin
            if (x == 799) begin
                x <= 0;

                if (y == 524)
                    y <= 0;
                else
                    y <= y + 1'b1;
            end
            else
                x <= x + 1'b1;
        end

    assign VGA_HS = ~(x >= 656 && x < 752);

    assign VGA_VS = ~(y >= 490 && y < 492);

    assign VGA_BLANK_N = (x < 640 && y < 480);

    assign VGA_SYNC_N = 1'b0;

    assign height = {2'b00, level[7:1]};

    assign sample_y = wave ? 9'd240 - height : 9'd240 + height;

    always @(posedge clock)
        if (reset) begin
            sample_count <= 0;

            for (i = 0; i < 160; i = i + 1)
                history[i] <= 9'd240;
        end
        else if (sample_count == 2499) begin
            sample_count <= 0;

            for (i = 0; i < 159; i = i + 1)
                history[i] <= history[i + 1];

            history[159] <= sample_y;
        end
        else
            sample_count <= sample_count + 1'b1;

    always @(posedge clock)
        if (reset) begin
            for (j = 0; j < 160; j = j + 1)
                screen[j] <= 9'd240;
        end
        else if (VGA_CLK && x == 799 && y == 479) begin
            for (j = 0; j < 160; j = j + 1)
                screen[j] <= history[j];
        end

    assign column = (x < 640) ? x[9:2] : 0;

    assign current_y = screen[column];

    assign previous_y = (column == 0) ?
                        current_y : screen[column - 1'b1];

    assign draw = (y == current_y) ||
                  ((x[1:0] == 0) &&
                  ((y >= previous_y && y <= current_y) ||
                   (y >= current_y && y <= previous_y)));

    assign VGA_R = 8'd0;

    assign VGA_G = (VGA_BLANK_N && draw) ? 8'd255 : 8'd0;

    assign VGA_B = 8'd0;

endmodule


module hex_display (note, valid, HEX1, HEX0);

    input [2:0] note;
    input valid;

    output reg [6:0] HEX1, HEX0;

    always @(*)
        if (!valid) begin
            HEX1 = 7'b1111111;
            HEX0 = 7'b1111111;
        end
        else begin
            case (note)
                3'd0: HEX1 = 7'b1000110;
                3'd1: HEX1 = 7'b0100001;
                3'd2: HEX1 = 7'b0000110;
                3'd3: HEX1 = 7'b0001110;
                3'd4: HEX1 = 7'b1000010;
                3'd5: HEX1 = 7'b0001000;
                3'd6: HEX1 = 7'b0000011;
                3'd7: HEX1 = 7'b1000110;
                default: HEX1 = 7'b1111111;
            endcase

            if (note == 3'd7)
                HEX0 = 7'b0010010;
            else
                HEX0 = 7'b0011001;
        end

endmodule
