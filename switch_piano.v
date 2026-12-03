module switch_piano (CLOCK_50, SW, KEY,
                     PS2_CLK, PS2_DAT,
                     AUD_ADCDAT, AUD_BCLK, AUD_ADCLRCK,
                     AUD_DACLRCK, AUD_DACDAT, AUD_XCK,
                     FPGA_I2C_SCLK, FPGA_I2C_SDAT,
                     VGA_CLK, VGA_HS, VGA_VS,
                     VGA_BLANK_N, VGA_SYNC_N,
                     VGA_R, VGA_G, VGA_B,
                     HEX1, HEX0);

    // CHANGED:
    // Added the provided PS/2 controller for keyboard input.
    // Replaced the single oscillator with 18 independent voices.
    // Added a mixer to combine the audio signals.
    // ADSR controls remain unchanged.

    input CLOCK_50;
    input [7:0] SW;
    input [3:0] KEY;

    inout PS2_CLK, PS2_DAT;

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

    wire [7:0] scan_code;
    wire received;

    wire [17:0] notes;
    wire [17:0] restart;

    wire [1:0] selected;
    wire [3:0] attack, decay, sustain, release_time;

    wire [161:0] voice_samples;

    wire signed [8:0] mixed_sample;
    wire signed [31:0] audio_sample;

    wire sample_tick;
    wire audio_out_allowed;
    wire write_audio;

    assign reset = ~KEY[3];

    PS2_Controller #(
        .INITIALIZE_MOUSE(0)
    ) PS2 (
        .CLOCK_50(CLOCK_50),
        .reset(reset),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT),
        .the_command(8'b0),
        .send_command(1'b0),
        .received_data(scan_code),
        .received_data_en(received),
        .command_was_sent(),
        .error_communication_timed_out()
    );

    note_selector NS (
        CLOCK_50, reset, scan_code, received, notes
    );

    note_detector ND (
        CLOCK_50, reset, notes, restart
    );

    adsr_control AC (
        CLOCK_50, reset, KEY[2:0], selected,
        attack, decay, sustain, release_time
    );

    genvar i;

    generate
        for (i = 0; i < 18; i = i + 1) begin : voices

            localparam [4:0] NOTE_NUMBER = i;

            note_voice NV (
                CLOCK_50, reset, NOTE_NUMBER,
                notes[i], restart[i],
                attack, decay, sustain, release_time,
                voice_samples[i*9 +: 9]
            );

        end
    endgenerate

    audio_mixer MIX (
        voice_samples, mixed_sample, audio_sample
    );

    audio_sync SYNC (
        CLOCK_50, reset, AUD_DACLRCK, sample_tick
    );

    assign write_audio = sample_tick & audio_out_allowed;

    vga_display VGA (
        CLOCK_50, reset, mixed_sample,
        VGA_CLK, VGA_HS, VGA_VS,
        VGA_BLANK_N, VGA_SYNC_N,
        VGA_R, VGA_G, VGA_B
    );

    hex_display HD (
        notes, HEX1, HEX0
    );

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


module note_selector (clock, reset, scan_code,
                      received, notes);

    // CHANGED:
    // Removed the priority encoder.
    // Each keyboard key controls one bit of an 18-bit register.
    // Pressing a key sets its bit to 1.
    // Releasing a key sets its bit to 0.
    // Multiple notes can be active simultaneously.

    input clock, reset, received;
    input [7:0] scan_code;

    output reg [17:0] notes;

    reg release_key;
    reg extended;

    always @(posedge clock)
        if (reset) begin

            notes <= 0;
            release_key <= 0;
            extended <= 0;

        end
        else if (received) begin

            if (scan_code == 8'hE0)
                extended <= 1;

            else if (scan_code == 8'hF0)
                release_key <= 1;

            else begin

                if (!extended)
                    case (scan_code)

                        8'h1C: notes[0]  <= ~release_key; // A = C4
                        8'h1D: notes[1]  <= ~release_key; // W = C#4
                        8'h1B: notes[2]  <= ~release_key; // S = D4
                        8'h24: notes[3]  <= ~release_key; // E = D#4
                        8'h23: notes[4]  <= ~release_key; // D = E4
                        8'h2B: notes[5]  <= ~release_key; // F = F4
                        8'h2C: notes[6]  <= ~release_key; // T = F#4
                        8'h34: notes[7]  <= ~release_key; // G = G4
                        8'h35: notes[8]  <= ~release_key; // Y = G#4
                        8'h33: notes[9]  <= ~release_key; // H = A4
                        8'h3C: notes[10] <= ~release_key; // U = A#4
                        8'h3B: notes[11] <= ~release_key; // J = B4
                        8'h42: notes[12] <= ~release_key; // K = C5
                        8'h44: notes[13] <= ~release_key; // O = C#5
                        8'h4B: notes[14] <= ~release_key; // L = D5
                        8'h4D: notes[15] <= ~release_key; // P = D#5
                        8'h4C: notes[16] <= ~release_key; // ; = E5
                        8'h52: notes[17] <= ~release_key; // ' = F5

                    endcase

                release_key <= 0;
                extended <= 0;

            end
        end

endmodule


module note_detector (clock, reset, notes, restart);

    // CHANGED:
    // Detects when each individual note is pressed.
    // Restarts only the corresponding oscillator and ADSR.
    // Other notes remain unaffected.

    input clock, reset;
    input [17:0] notes;

    output [17:0] restart;

    reg [17:0] previous_notes;

    always @(posedge clock)
        if (reset)
            previous_notes <= 0;
        else
            previous_notes <= notes;

    assign restart = notes & ~previous_notes;

endmodule


module note_rom (note, limit);

    // CHANGED:
    // Expanded from 8 notes to 18 notes.
    // Added the frequencies for sharps and flats.
    // The frequency counter remains 17 bits.

    input [4:0] note;
    output reg [16:0] limit;

    always @(*)
        case (note)

            5'd0:  limit = 17'd95555; // C4
            5'd1:  limit = 17'd90192; // C#4
            5'd2:  limit = 17'd85130; // D4
            5'd3:  limit = 17'd80352; // D#4
            5'd4:  limit = 17'd75842; // E4
            5'd5:  limit = 17'd71585; // F4
            5'd6:  limit = 17'd67568; // F#4
            5'd7:  limit = 17'd63775; // G4
            5'd8:  limit = 17'd60196; // G#4
            5'd9:  limit = 17'd56817; // A4
            5'd10: limit = 17'd53628; // A#4
            5'd11: limit = 17'd50618; // B4
            5'd12: limit = 17'd47777; // C5
            5'd13: limit = 17'd45096; // C#5
            5'd14: limit = 17'd42565; // D5
            5'd15: limit = 17'd40176; // D#5
            5'd16: limit = 17'd37921; // E5
            5'd17: limit = 17'd35792; // F5

            default: limit = 17'd95555;

        endcase

endmodule


module note_voice (clock, reset, note,
                   valid, restart,
                   attack, decay, sustain, release_time,
                   sample);

    // NEW MODULE:
    // Combines the existing frequency ROM, counter,
    // comparator, T flip-flop and ADSR FSM.
    // Each copy generates one independent musical note.

    input clock, reset;
    input valid, restart;

    input [4:0] note;

    input [3:0] attack;
    input [3:0] decay;
    input [3:0] sustain;
    input [3:0] release_time;

    output signed [8:0] sample;

    wire [16:0] limit;
    wire [16:0] count;

    wire toggle;
    wire wave;

    wire [7:0] level;
    wire [2:0] state;

    wire signed [8:0] amplitude;

    note_rom ROM (
        note, limit
    );

    frequency_counter FC (
        clock, reset, restart, toggle, count
    );

    frequency_comparator COMP (
        count, limit, toggle
    );

    t_flip_flop TFF (
        clock, reset, restart, toggle, wave
    );

    adsr_fsm AF (
        clock, reset, valid, restart,
        attack, decay, sustain, release_time,
        level, state
    );

    assign amplitude = {1'b0, level};

    assign sample = wave ? amplitude : -amplitude;

endmodule


module audio_mixer (voice_samples,
                    mixed_sample, audio_sample);

    // NEW MODULE:
    // Adds the audio signals from all 18 notes.
    // Uses a 14-bit signed sum to prevent overflow.
    // Scales the sum for the audio controller and VGA.

    input [161:0] voice_samples;

    output signed [8:0] mixed_sample;
    output signed [31:0] audio_sample;

    reg signed [13:0] total;

    integer i;

    always @(*) begin

        total = 0;

        for (i = 0; i < 18; i = i + 1)
            total = total +
                    $signed(voice_samples[i*9 +: 9]);

    end

    assign mixed_sample = total >>> 5;

    assign audio_sample = {total, 18'b0};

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


module vga_display (clock, reset, mixed_sample,
                    VGA_CLK, VGA_HS, VGA_VS,
                    VGA_BLANK_N, VGA_SYNC_N,
                    VGA_R, VGA_G, VGA_B);

    // CHANGED:
    // Replaced the single wave and ADSR level inputs
    // with the combined audio sample from the mixer.
    // The original VGA timing and drawing logic are unchanged.

    input clock, reset;
    input signed [8:0] mixed_sample;

    output reg VGA_CLK;
    output VGA_HS, VGA_VS;
    output VGA_BLANK_N, VGA_SYNC_N;
    output [7:0] VGA_R, VGA_G, VGA_B;

    reg [9:0] x, y;
    reg [11:0] sample_count;

    reg [8:0] history [0:159];
    reg [8:0] screen [0:159];

    wire [8:0] sample_y;
    wire signed [9:0] position_y;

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

    assign position_y = 10'sd240 - mixed_sample;

    assign sample_y = position_y[8:0];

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

    assign VGA_G = (VGA_BLANK_N && draw) ?
                   8'd255 : 8'd0;

    assign VGA_B = 8'd0;

endmodule


module hex_display (notes, HEX1, HEX0);

    // CHANGED:
    // Displays the number of keys currently held down.
    // Counts the active bits in the 18-bit note register.
    // Displays the result as two decimal digits.

    input [17:0] notes;

    output reg [6:0] HEX1, HEX0;

    reg [4:0] count;
    reg [3:0] units;

    integer i;

    always @(*) begin

        count = 0;

        for (i = 0; i < 18; i = i + 1)
            count = count + notes[i];

        if (count >= 10) begin

            HEX1 = 7'b1111001;
            units = count - 10;

        end
        else begin

            HEX1 = 7'b1000000;
            units = count;

        end

        case (units)

            4'd0: HEX0 = 7'b1000000;
            4'd1: HEX0 = 7'b1111001;
            4'd2: HEX0 = 7'b0100100;
            4'd3: HEX0 = 7'b0110000;
            4'd4: HEX0 = 7'b0011001;
            4'd5: HEX0 = 7'b0010010;
            4'd6: HEX0 = 7'b0000010;
            4'd7: HEX0 = 7'b1111000;
            4'd8: HEX0 = 7'b0000000;
            4'd9: HEX0 = 7'b0010000;

            default: HEX0 = 7'b1111111;

        endcase

    end

endmodule
