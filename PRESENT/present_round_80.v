`timescale 1ns/1ps

module present_round_80 (
    input  wire [63:0] data_in,
    input  wire [63:0] round_key,
    output wire [63:0] data_out
);
    function [3:0] sbox;
        input [3:0] x;
        begin
            case (x)
                4'h0: sbox = 4'hC; 4'h1: sbox = 4'h5;
                4'h2: sbox = 4'h6; 4'h3: sbox = 4'hB;
                4'h4: sbox = 4'h9; 4'h5: sbox = 4'h0;
                4'h6: sbox = 4'hA; 4'h7: sbox = 4'hD;
                4'h8: sbox = 4'h3; 4'h9: sbox = 4'hE;
                4'hA: sbox = 4'hF; 4'hB: sbox = 4'h8;
                4'hC: sbox = 4'h4; 4'hD: sbox = 4'h7;
                4'hE: sbox = 4'h1; 4'hF: sbox = 4'h2;
                default: sbox = 4'hx;
            endcase
        end
    endfunction

    wire [63:0] after_xor = data_in ^ round_key;
    wire [63:0] after_sbox;

    genvar n, i;
    generate
        for (n = 0; n < 16; n = n + 1) begin : substitute
            assign after_sbox[4*n +: 4] = sbox(after_xor[4*n +: 4]);
        end
        for (i = 0; i < 63; i = i + 1) begin : permute
            assign data_out[(16*i)%63] = after_sbox[i];
        end
    endgenerate

    assign data_out[63] = after_sbox[63];
endmodule