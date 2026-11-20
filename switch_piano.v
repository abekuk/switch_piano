module switch_piano (CLOCK_50, SW, KEY,
                     AUD_ADCDAT, AUD_BCLK, AUD_ADCLRCK, AUD_DACLRCK, AUD_DACDAT, AUD_XCK,
                     FPGA_I2C_SCLK, FPGA_I2C_SDAT);
    input  CLOCK_50;
    input  [7:0] SW;
    input  [3:0] KEY;

    input  AUD_ADCDAT;
    inout  AUD_BCLK;
    inout  AUD_ADCLRCK;
    inout  AUD_DACLRCK;
    output AUD_DACDAT;
    output AUD_XCK;

    output FPGA_I2C_SCLK;
    inout  FPGA_I2C_SDAT;

    wire reset;
    wire [2:0] note;
    wire valid;

    reg [2:0] previous_note;
    reg previous_valid;

    reg [16:0] limit;
    reg [16:0] count;
    reg wave;

    assign reset = ~KEY[0];

    note_selector NS (SW, note, valid);

    always @(*)
        case (note)
            3'd0: limit = 17'd95553; // C4
            3'd1: limit = 17'd85132; // D4
            3'd2: limit = 17'd75841; // E4
            3'd3: limit = 17'd71585; // F4
            3'd4: limit = 17'd63775; // G4
            3'd5: limit = 17'd56817; // A4
            3'd6: limit = 17'd50618; // B4
            3'd7: limit = 17'd47778; // C5
            default: limit = 17'd95553;
        endcase

    always @(posedge CLOCK_50)
        if (reset) begin
            count <= 0;
            wave <= 0;
            previous_note <= 0;
            previous_valid <= 0;
        end
        else begin
            previous_note <= note;
            previous_valid <= valid;

            if (!valid || note != previous_note || !previous_valid) begin
                count <= 0;
                wave <= 0;
            end
            else if (count == limit) begin
                count <= 0;
                wave <= ~wave;
            end
            else
                count <= count + 1'b1;
        end

    reg [31:0] audio_sample;

    always @(*)
        if (!valid)
            audio_sample = 32'd0;
        else if (wave)
            audio_sample = 32'd196608000;
        else
            audio_sample = -32'd196608000;

    reg lrclk1, lrclk2, lrclk3;
    wire sample_tick;
    wire audio_out_allowed;
    wire write_audio;

    always @(posedge CLOCK_50)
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
    assign write_audio = sample_tick & audio_out_allowed;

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

    Audio_and_Video_Config audio_config (
        .CLOCK_50(CLOCK_50),
        .reset(reset),

        .I2C_SDAT(FPGA_I2C_SDAT),
        .I2C_SCLK(FPGA_I2C_SCLK)
    );
endmodule

module note_selector (SW, note, valid);
    input  [7:0] SW;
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
