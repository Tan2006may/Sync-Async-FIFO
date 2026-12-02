`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/30/2026 10:41:56 AM
// Design Name: 
// Module Name: syncFIFO
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module syncFIFO(
    input clk,rst,
    input [7:0] wdata,
    input ren, wen,
    output reg [7:0] rdata,
    output reg full, empty
    );
    reg [2:0] wp,rp;
    reg [7:0] mem[7:0];
    wire do_rd,do_wr;
    
    assign do_rd=(!empty & ren);
    assign do_wr=(!full & wen);
 
    //writer
    always @(posedge clk) begin
        if(rst) begin
            wp<=0;
        end
        else begin
           if(do_wr) begin
               mem[wp]<=wdata;
               wp<=(wp+3'd1);
           end
        end
    end
    
    //reader
    always @(posedge clk) begin
        if(rst) begin
            rp<=0;
        end
        else begin
            if(do_rd) begin
                rdata<=mem[rp];
                rp<=(rp+3'd1);
             end
        end
     end
        
     //full empty 
     always @(posedge clk) begin
        if(rst) begin
            full<=0;
            empty<=1;
            end
        else begin
            case({do_rd,do_wr})
                2'b10:begin
                    full<=0;
                    empty<=(rp+3'd1==wp);
                    end
                2'b01:begin
                    empty<=0;
                    full<=(wp+3'd1==rp);
                    end
               endcase
            end
     end     
       
        
            
          
            
            
    
    
    
    
    
endmodule
