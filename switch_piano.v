module switch_piano (SW, note, valid);
    input  [7:0] SW;
    output [2:0] note;
    output valid;

    note_selector NS (SW, note, valid);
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
