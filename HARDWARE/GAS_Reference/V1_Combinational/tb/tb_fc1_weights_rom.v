`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.12.2026 17:19:04
// Design Name: 
// Module Name: tb_fc1_weights_rom
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////



module tb_fc1_weights_rom;

    reg clka;
    reg [5:0] addra;

    wire [18:0] douta;

    integer passed;
    integer failed;

    fc1_weights_rom uut (
        .clka(clka),
        .addra(addra),
        .douta(douta)
    );

    // Clock generation: 100 MHz
    initial clka = 1'b0;

    always #5 clka = ~clka;

    task check_rom;

        input [5:0] address;
        input [18:0] expected;

        begin

            @(negedge clka);
            addra = address;

            @(posedge clka);
            #1;

            if (douta === expected) begin

                $display("PASSED: Address=%0d RTL=%h Expected=%h",
                         address, douta, expected);

                passed = passed + 1;

            end
            else begin

                $display("FAILED: Address=%0d RTL=%h Expected=%h",
                         address, douta, expected);

                failed = failed + 1;

            end

        end

    endtask

    initial begin

        addra = 6'd0;
        passed = 0;
        failed = 0;

        check_rom(6'd0,  19'h37DDB);
        check_rom(6'd1,  19'h7E811);
        check_rom(6'd2,  19'h1A77D);
        check_rom(6'd63, 19'h5BACA);

        $display("------------------------------");
        $display("Tests Passed: %0d", passed);
        $display("Tests Failed: %0d", failed);

        if (failed == 0)
            $display("FC1 WEIGHT ROM TEST PASSED");
        else
            $display("FC1 WEIGHT ROM TEST FAILED");

        $finish;

    end

endmodule
