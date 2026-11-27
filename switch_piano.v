
module switch_piano (CLOCK_50, SW, KEY,
                   AUD_ADCDAT, AUD_BCLK, AUD_ADCLRCK,
                   AUD_DACLRCK, AUD_DACDAT, AUD_XCK,
                   FPGA_I2C_SCLK, FPGA_I2C_SDAT,
                   VGA_CLK, VGA_HS, VGA_VS,
                   VGA_BLANK_N, VGA_SYNC_N,
                   VGA_R, VGA_G, VGA_B,
                   HEX0, HEX1);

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

    output [6:0] HEX0, HEX1;

    wire reset;
    wire valid, restart;
    wire [2:0] note, held_note;

    wire [16:0] limit, count;
    wire toggle, wave;

    wire [2:0] press;
    wire [1:0] selected;

    wire [3:0] attack, decay;
    wire [3:0] sustain, release_time;

    wire adsr_tick;
    wire [7:0] level;
    wire [2:0] state;

    wire [31:0] amplitude;
    wire [31:0] audio_sample;

    wire sample_tick;
    wire audio_out_allowed;
    wire write_audio;

    wire [9:0] x, y;
    wire visible;
    wire [8:0] read_address;
    wire [8:0] sample;

    wire wave_pixel, adsr_pixel;
    wire bar_pixel, selected_pixel;
    wire frame_tick;

    assign reset = ~KEY[3];

    note_selector NS (SW, note, valid);

    hex_display HD (note, valid, HEX1, HEX0);

    note_register NR (CLOCK_50, reset,
                      note, valid, held_note);

    note_rom ROM (held_note, limit);

    note_detector ND (CLOCK_50, reset,
                      note, valid, restart);

    frequency_counter FC (CLOCK_50, reset,
                          restart, toggle, count);

    frequency_comparator COMP (count, limit, toggle);

    t_flip_flop TFF (CLOCK_50, reset,
                    restart, toggle, wave);

    button_controller BC (CLOCK_50, reset,
                          KEY[2:0], press);

    adsr_selector AS (CLOCK_50, reset,
                      press[0], selected);

    adsr_registers AR (CLOCK_50, reset, selected,
                       press[1], press[2],
                       attack, decay, sustain,
                       release_time);

    adsr_counter AC (CLOCK_50, reset, adsr_tick);

    adsr_fsm AF (CLOCK_50, reset, valid,
                 restart, adsr_tick,
                 attack, decay, sustain,
                 release_time, level, state);

    amplitude_scaler AMP (level, amplitude);

    amplitude_mux MUX (wave, amplitude, audio_sample);

    audio_sync SYNC (CLOCK_50, reset,
                     AUD_DACLRCK, sample_tick);

    assign write_audio = sample_tick & audio_out_allowed;

    vga_clock VC (CLOCK_50, reset, VGA_CLK);

    vga_counter VCOUNT (CLOCK_50, reset,
                        VGA_CLK, x, y, frame_tick);

    vga_sync VSYNC (x, y, VGA_HS, VGA_VS, visible);

    waveform_buffer WB (CLOCK_50, reset,
                        write_audio, audio_sample,
                        frame_tick, read_address,
                        sample);

    waveform_renderer WR (x, y, sample,
                          read_address, wave_pixel);

    adsr_renderer ARender (x, y, attack, decay,
                           sustain, release_time,
                           adsr_pixel);

    parameter_renderer PR (x, y, selected,
                           attack, decay, sustain,
                           release_time,
                           bar_pixel, selected_pixel);

    vga_renderer VR (x, y, visible,
                     wave_pixel, adsr_pixel,
                     bar_pixel, selected_pixel,
                     VGA_R, VGA_G, VGA_B);

    assign VGA_BLANK_N = visible;
    assign VGA_SYNC_N = 1'b0;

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
        if      (SW[7]) note = 3'd7;
        else if (SW[6]) note = 3'd6;
        else if (SW[5]) note = 3'd5;
        else if (SW[4]) note = 3'd4;
        else if (SW[3]) note = 3'd3;
        else if (SW[2]) note = 3'd2;
        else if (SW[1]) note = 3'd1;
        else            note = 3'd0;

endmodule


module note_register (clock, reset, note,
                      valid, held_note);

    input clock, reset, valid;
    input [2:0] note;
    output reg [2:0] held_note;

    always @(posedge clock)
        if (reset)
            held_note <= 0;
        else if (valid)
            held_note <= note;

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


module note_detector (clock, reset, note,
                      valid, restart);

    input clock, reset, valid;
    input [2:0] note;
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

    assign restart = valid &&
                     (!previous_valid ||
                      note != previous_note);

endmodule


module frequency_counter (clock, reset, restart,
                          toggle, count);

    input clock, reset, restart, toggle;
    output reg [16:0] count;

    always @(posedge clock)
        if (reset || restart || toggle)
            count <= 0;
        else
            count <= count + 1'b1;

endmodule


module frequency_comparator (count, limit, toggle);

    input [16:0] count, limit;
    output toggle;

    assign toggle = (count == limit);

endmodule


module t_flip_flop (clock, reset, restart, T, Q);

    input clock, reset, restart, T;
    output reg Q;

    always @(posedge clock)
        if (reset || restart)
            Q <= 0;
        else if (T)
            Q <= ~Q;

endmodule


module button_controller (clock, reset, KEY, press);

    input clock, reset;
    input [2:0] KEY;
    output reg [2:0] press;

    reg [18:0] count;
    reg [2:0] key1, key2;
    reg [2:0] previous_key;
    reg [2:0] stable_key;

    always @(posedge clock)
        if (reset) begin
            count <= 0;
            key1 <= 3'b111;
            key2 <= 3'b111;
            previous_key <= 3'b111;
            stable_key <= 3'b111;
            press <= 0;
        end
        else begin
            key1 <= KEY;
            key2 <= key1;
            press <= 0;

            if (count == 19'd499999) begin
                count <= 0;
                previous_key <= key2;

                if (key2 == previous_key) begin
                    press <= stable_key & ~key2;
                    stable_key <= key2;
                end
            end
            else
                count <= count + 1'b1;
        end

endmodule


module adsr_selector (clock, reset, select_press,
                     selected);

    input clock, reset, select_press;
    output reg [1:0] selected;

    always @(posedge clock)
        if (reset)
            selected <= 0;
        else if (select_press)
            selected <= selected + 1'b1;

endmodule


module adsr_registers (clock, reset, selected,
                       increase, decrease,
                       attack, decay, sustain,
                       release_time);

    input clock, reset, increase, decrease;
    input [1:0] selected;

    output reg [3:0] attack, decay;
    output reg [3:0] sustain, release_time;

    always @(posedge clock)
        if (reset) begin
            attack <= 4'd2;
            decay <= 4'd3;
            sustain <= 4'd10;
            release_time <= 4'd4;
        end
        else if (increase && !decrease)
            case (selected)
                2'd0: if (attack < 15)
                          attack <= attack + 1'b1;
                2'd1: if (decay < 15)
                          decay <= decay + 1'b1;
                2'd2: if (sustain < 15)
                          sustain <= sustain + 1'b1;
                2'd3: if (release_time < 15)
                          release_time <= release_time + 1'b1;
            endcase
        else if (decrease && !increase)
            case (selected)
                2'd0: if (attack > 0)
                          attack <= attack - 1'b1;
                2'd1: if (decay > 0)
                          decay <= decay - 1'b1;
                2'd2: if (sustain > 0)
                          sustain <= sustain - 1'b1;
                2'd3: if (release_time > 0)
                          release_time <= release_time - 1'b1;
            endcase

endmodule


module adsr_counter (clock, reset, tick);

    input clock, reset;
    output tick;

    reg [13:0] count;

    assign tick = (count == 14'd12499);

    always @(posedge clock)
        if (reset || tick)
            count <= 0;
        else
            count <= count + 1'b1;

endmodule


module adsr_fsm (clock, reset, valid, new_note, tick,
                 attack, decay, sustain, release_time,
                 level, state);

    input clock, reset, valid, new_note, tick;

    input [3:0] attack, decay;
    input [3:0] sustain, release_time;

    output reg [7:0] level;
    output reg [2:0] state;

    reg [3:0] delay_count;

    wire [7:0] sustain_level;

    assign sustain_level = {sustain, sustain};

    parameter IDLE    = 3'd0,
              ATTACK  = 3'd1,
              DECAY   = 3'd2,
              SUSTAIN = 3'd3,
              RELEASE = 3'd4;

    always @(posedge clock)
        if (reset) begin
            state <= IDLE;
            level <= 0;
            delay_count <= 0;
        end
        else if (new_note) begin
            state <= ATTACK;
            level <= 0;
            delay_count <= 0;
        end
        else if (!valid && state != IDLE &&
                 state != RELEASE) begin
            state <= RELEASE;
            delay_count <= 0;
        end
        else if (tick)
            case (state)

                IDLE: begin
                    level <= 0;
                    delay_count <= 0;

                    if (valid)
                        state <= ATTACK;
                end

                ATTACK:
                    if (level == 255) begin
                        state <= DECAY;
                        delay_count <= 0;
                    end
                    else if (delay_count >= attack) begin
                        level <= level + 1'b1;
                        delay_count <= 0;
                    end
                    else
                        delay_count <= delay_count + 1'b1;

                DECAY:
                    if (level <= sustain_level) begin
                        level <= sustain_level;
                        state <= SUSTAIN;
                        delay_count <= 0;
                    end
                    else if (delay_count >= decay) begin
                        level <= level - 1'b1;
                        delay_count <= 0;
                    end
                    else
                        delay_count <= delay_count + 1'b1;

                SUSTAIN: begin
                    level <= sustain_level;
                    delay_count <= 0;
                end

                RELEASE:
                    if (level == 0) begin
                        state <= IDLE;
                        delay_count <= 0;
                    end
                    else if (delay_count >= release_time) begin
                        level <= level - 1'b1;
                        delay_count <= 0;
                    end
                    else
                        delay_count <= delay_count + 1'b1;

                default: begin
                    state <= IDLE;
                    level <= 0;
                    delay_count <= 0;
                end

            endcase

endmodule


module amplitude_scaler (level, amplitude);

    input [7:0] level;
    output [31:0] amplitude;

    assign amplitude = level * 32'd771011;

endmodule


module amplitude_mux (wave, amplitude, audio_sample);

    input wave;
    input [31:0] amplitude;
    output reg [31:0] audio_sample;

    always @(*)
        if (wave)
            audio_sample = amplitude;
        else
            audio_sample = -amplitude;

endmodule


module audio_sync (clock, reset, lrclk, sample_tick);

    input clock, reset, lrclk;
    output sample_tick;

    reg lrclk1, lrclk2, lrclk3;

    always @(posedge clock)
        if (reset) begin
            lrclk1 <= 0;
            lrclk2 <= 0;
            lrclk3 <= 0;
        end
        else begin
            lrclk1 <= lrclk;
            lrclk2 <= lrclk1;
            lrclk3 <= lrclk2;
        end

    assign sample_tick = lrclk2 & ~lrclk3;

endmodule


module vga_clock (clock, reset, pixel_clock);

    input clock, reset;
    output reg pixel_clock;

    always @(posedge clock)
        if (reset)
            pixel_clock <= 0;
        else
            pixel_clock <= ~pixel_clock;

endmodule


module vga_counter (clock, reset, pixel_clock,
                    x, y, frame_tick);

    input clock, reset, pixel_clock;

    output reg [9:0] x, y;
    output frame_tick;

    assign frame_tick = pixel_clock &&
                        x == 799 && y == 524;

    always @(posedge clock)
        if (reset) begin
            x <= 0;
            y <= 0;
        end
        else if (pixel_clock)
            if (x == 799) begin
                x <= 0;

                if (y == 524)
                    y <= 0;
                else
                    y <= y + 1'b1;
            end
            else
                x <= x + 1'b1;

endmodule


module vga_sync (x, y, HS, VS, visible);

    input [9:0] x, y;
    output HS, VS, visible;

    assign HS = !(x >= 656 && x < 752);
    assign VS = !(y >= 490 && y < 492);
    assign visible = (x < 640 && y < 480);

endmodule


module waveform_buffer (clock, reset, write_audio,
                        audio_sample, frame_tick,
                        read_address, sample);

    input clock, reset, write_audio, frame_tick;
    input [31:0] audio_sample;
    input [8:0] read_address;

    output [8:0] sample;

    reg [8:0] memory [0:1023];

    reg write_bank;
    reg read_bank;
    reg ready;
    reg full;

    reg [8:0] write_address;

    always @(posedge clock)
        if (reset) begin
            write_bank <= 0;
            read_bank <= 1;
            write_address <= 0;
            ready <= 0;
            full <= 0;
        end
        else if (frame_tick && full) begin
            read_bank <= write_bank;
            write_bank <= ~write_bank;
            write_address <= 0;
            ready <= 1;
            full <= 0;
        end
        else if (write_audio && !full) begin
            memory[{write_bank, write_address}]
                <= audio_sample[31:23];

            if (write_address == 511)
                full <= 1;
            else
                write_address <= write_address + 1'b1;
        end

    assign sample = ready ?
                    memory[{read_bank, read_address}]
                    : 9'd0;

endmodule


module waveform_renderer (x, y, sample,
                          read_address, wave_pixel);

    input [9:0] x, y;
    input [8:0] sample;

    output [8:0] read_address;
    output wave_pixel;

    wire signed [10:0] signed_sample;
    wire signed [10:0] wave_y;

    assign read_address = x - 64;

    assign signed_sample = $signed(sample);

    assign wave_y = 11'sd120 -
                    signed_sample * 3;

    assign wave_pixel =
        x >= 64 && x < 576 &&
        y >= wave_y &&
        y <= wave_y + 2;

endmodule


module adsr_renderer (x, y, attack, decay,
                      sustain, release_time,
                      adsr_pixel);

    input [9:0] x, y;

    input [3:0] attack, decay;
    input [3:0] sustain, release_time;

    output reg adsr_pixel;

    wire [9:0] x0, x1, x2, x3, x4;
    wire [9:0] sustain_y;

    reg [19:0] left_side;
    reg [19:0] right_side;
    reg [9:0] width;

    assign x0 = 32;
    assign x1 = x0 + 16 + attack * 8;
    assign x2 = x1 + 16 + decay * 8;
    assign x3 = x2 + 128;
    assign x4 = x3 + 16 + release_time * 8;

    assign sustain_y = 360 - sustain * 8;

    always @(*) begin

        adsr_pixel = 0;
        left_side = 0;
        right_side = 0;
        width = 0;

        if (y >= 240 && y <= 360) begin

            if (x >= x0 && x < x1) begin
                width = x1 - x0;
                left_side = (360 - y) * width;
                right_side = (x - x0) * 120;

                if (left_side <= right_side + width &&
                    right_side <= left_side + width)
                    adsr_pixel = 1;
            end

            else if (x >= x1 && x < x2) begin
                width = x2 - x1;
                left_side = (y - 240) * width;
                right_side = (x - x1) *
                             (sustain_y - 240);

                if (left_side <= right_side + width &&
                    right_side <= left_side + width)
                    adsr_pixel = 1;
            end

            else if (x >= x2 && x < x3) begin
                if (y >= sustain_y &&
                    y <= sustain_y + 2)
                    adsr_pixel = 1;
            end

            else if (x >= x3 && x <= x4 &&
                     y >= sustain_y) begin
                width = x4 - x3;
                left_side = (y - sustain_y) * width;
                right_side = (x - x3) *
                             (360 - sustain_y);

                if (left_side <= right_side + width &&
                    right_side <= left_side + width)
                    adsr_pixel = 1;
            end

        end

    end

endmodule


module parameter_renderer (x, y, selected,
                           attack, decay, sustain,
                           release_time,
                           bar_pixel, selected_pixel);

    input [9:0] x, y;
    input [1:0] selected;

    input [3:0] attack, decay;
    input [3:0] sustain, release_time;

    output bar_pixel, selected_pixel;

    reg [3:0] value;
    reg [9:0] start_x;
    reg [1:0] parameter_number;

    always @(*)
        if (x < 160) begin
            value = attack;
            start_x = 20;
            parameter_number = 0;
        end
        else if (x < 320) begin
            value = decay;
            start_x = 180;
            parameter_number = 1;
        end
        else if (x < 480) begin
            value = sustain;
            start_x = 340;
            parameter_number = 2;
        end
        else begin
            value = release_time;
            start_x = 500;
            parameter_number = 3;
        end

    assign bar_pixel =
        y >= 425 && y < 440 &&
        x >= start_x &&
        x < start_x + value * 8;

    assign selected_pixel =
        parameter_number == selected &&
        x >= start_x &&
        x < start_x + 120 &&
        y >= 450 && y < 454;

endmodule


module vga_renderer (x, y, visible,
                     wave_pixel, adsr_pixel,
                     bar_pixel, selected_pixel,
                     R, G, B);

    input [9:0] x, y;

    input visible, wave_pixel, adsr_pixel;
    input bar_pixel, selected_pixel;

    output reg [7:0] R, G, B;

    always @(*)
        if (!visible) begin
            R = 0;
            G = 0;
            B = 0;
        end
        else if (wave_pixel) begin
            R = 0;
            G = 255;
            B = 100;
        end
        else if (adsr_pixel || bar_pixel) begin
            R = 0;
            G = 180;
            B = 255;
        end
        else if (selected_pixel) begin
            R = 255;
            G = 255;
            B = 255;
        end
        else if (y == 220 || y == 390 ||
                 x[4:0] == 0 || y[4:0] == 0) begin
            R = 30;
            G = 40;
            B = 50;
        end
        else begin
            R = 10;
            G = 15;
            B = 25;
        end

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
