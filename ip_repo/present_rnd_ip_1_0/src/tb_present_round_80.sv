`timescale 1ns/1ps

module tb_present_round_80;
    reg [63:0] data_in, round_key;
    wire [63:0] data_out;
    reg [63:0] one_bit_input;
    integer i;

    present_round_80 dut (.*);

    task automatic check_round(input [63:0] data, key, expected);
        data_in = data;
        round_key = key;
        #1;
        if (data_out !== expected)
            $fatal(1, "data=%h key=%h got=%h expected=%h",
                   data, key, data_out, expected);
    endtask

    initial begin
        check_round(64'h0, 64'h0, 64'hFFFFFFFF00000000);

        check_round(64'h0123456789ABCDEF, 64'h0,
                    64'h9B70E16C32E559A6);
        if (dut.after_sbox !== 64'hC56B90AD3EF84712)
            $fatal(1, "S-box table/order mismatch: %h", dut.after_sbox);

        check_round(64'h0123456789ABCDEF, 64'h0F1E2D3C4B5A6978,
                    64'hA90F90DB3C6A741D);

        // S(5)=0. Select one nibble that produces 1, 2, 4 or 8.
        for (i = 0; i < 64; i = i + 1) begin
            one_bit_input = 64'h5555555555555555;
            case (i % 4)
                0: one_bit_input[4*(i/4) +: 4] = 4'hE;
                1: one_bit_input[4*(i/4) +: 4] = 4'hF;
                2: one_bit_input[4*(i/4) +: 4] = 4'hC;
                3: one_bit_input[4*(i/4) +: 4] = 4'hB;
            endcase
            check_round(one_bit_input, 64'h0,
                        64'h1 << (16*(i%4) + i/4));
        end

        $display("PASS: PRESENT round, all S-box entries and all 64 permutation positions");
        $finish;
    end
endmodule