`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/30/2026 12:53:27 PM
// Design Name: 
// Module Name: async_fifo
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


module async_fifo(
    input wclk, rclk,rst,
    input ren,wen,
    input [7:0] wdata,
    output reg [7:0] rdata,
    output reg full,empty
    );
    
    reg [7:0] mem[7:0];
    reg [3:0] bwp,gwp;
    reg [3:0] brp,grp;
    wire do_wr,do_rd;
    wire fulln, emptyn;
    assign do_wr=(!full & wen);
    assign do_rd=(!empty & ren);
    
    //write domain
    
    //rd->wr sync
    reg [3:0] q1,q2;
    always @(posedge wclk) begin
        if(rst) begin
            q1<=0;
            q2<=0;
            end
        else begin
            q1<=grp;
            q2<=q1;
            end
    end
    wire [3:0] wbn, wgn;
    always @(posedge wclk) begin
        if(rst) begin
            bwp<=4'd0;
            gwp<=4'd0;
            full<=0;
            end
        else begin
            if(do_wr) begin
                mem[bwp[2:0]]<=wdata;
                bwp<=wbn;
                gwp<=wgn;
                end
             full<=fulln;
        end
    end
   
    assign wbn=bwp+ (do_wr?4'd1:4'd0);
    assign wgn=(wbn >> 1) ^ wbn;
    assign fulln= (wgn=={~q2[3:2],q2[1:0]});
    
    //read domain
    
    //wr->rd sync
    reg [3:0] q3,q4;
    always @(posedge rclk) begin
        if(rst) begin
            q3<=0;
            q4<=0;
            end
        else begin
            q3<=gwp;
            q4<=q3;
            end
    end 
    wire [3:0] rbn, rgn;
    always @(posedge rclk) begin
        if(rst) begin
            rdata<=8'd0;
            brp<=4'd0;
            grp<=4'd0;
            empty<=1;
        end
        else begin
            if(do_rd) begin
                rdata<=mem[brp[2:0]];
                brp<=rbn;
                grp<=rgn;
                end
            empty<=emptyn;
        end
     end
     
    assign rbn=brp+ (do_rd?4'd1:4'd0);
    assign rgn=(rbn >> 1) ^ rbn;
    assign emptyn=(rgn==q4);
      
endmodule
