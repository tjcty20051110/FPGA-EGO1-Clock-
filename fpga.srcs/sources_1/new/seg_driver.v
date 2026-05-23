module seg_driver(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [3:0] min_tens, min_ones,
    input  wire [3:0] sec_tens, sec_ones,
    input  wire [3:0] ms_tens,  ms_ones,
    input  wire [1:0] lap_idx,
    input  wire [2:0] state,
    output reg  [7:0] seg_cs,
    output reg  [7:0] seg_data_0,
    output reg  [7:0] seg_data_1
);

    localparam ST_RUNNING   = 3'd1;
    localparam ST_COUNTDOWN = 3'd3;
    localparam ST_LAP_VIEW  = 3'd5;

    function [7:0] seg_decode;
        input [3:0] num;
        begin
            case (num)
                4'd0:  seg_decode = 8'h3F;
                4'd1:  seg_decode = 8'h06;
                4'd2:  seg_decode = 8'h5B;
                4'd3:  seg_decode = 8'h4F;
                4'd4:  seg_decode = 8'h66;
                4'd5:  seg_decode = 8'h6D;
                4'd6:  seg_decode = 8'h7D;
                4'd7:  seg_decode = 8'h07;
                4'd8:  seg_decode = 8'h7F;
                4'd9:  seg_decode = 8'h6F;
                4'd10: seg_decode = 8'h77; // A
                4'd11: seg_decode = 8'h7C; // b
                4'd12: seg_decode = 8'h39; // C
                4'd13: seg_decode = 8'h5E; // d
                4'd14: seg_decode = 8'h79; // E
                4'd15: seg_decode = 8'h71; // F
                default: seg_decode = 8'h00;
            endcase
        end
    endfunction

    reg [2:0] scan_cnt;
    reg [16:0] scan_cnt_div;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin scan_cnt_div <= 0; scan_cnt <= 0; end
        else if (scan_cnt_div >= 17'd99_999) begin
            scan_cnt_div <= 0;
            scan_cnt <= scan_cnt + 1'b1;
        end else scan_cnt_div <= scan_cnt_div + 1'b1;

    reg [3:0] disp [0:7];
    always @(*) begin
        disp[7] = (state == ST_LAP_VIEW) ? 4'hC :
                  (state == ST_COUNTDOWN) ? 4'hD :
                  (state == ST_RUNNING)   ? 4'hA :
                                            4'hF;
        disp[6] = {2'b0, lap_idx};
        disp[5] = min_tens;  disp[4] = min_ones;
        disp[3] = sec_tens;  disp[2] = sec_ones;
        disp[1] = ms_tens;   disp[0] = ms_ones;
    end

    // ================== 修改从这里开始 ==================
    // 把 disp 索引倒序，让 BIT1(最左) 显示高位信息，BIT8(最右) 显示低位信息
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin seg_cs <= 8'b0; seg_data_0 <= 8'b0; seg_data_1 <= 8'b0; end
        else begin
            seg_cs <= 8'b0;
            case (scan_cnt)
                // BIT1 (最左边) ← 状态字符
                3'd0: begin seg_cs <= 8'b0000_0001; seg_data_0 <= seg_decode(disp[7]); end
                // BIT2 ← 圈号
                3'd1: begin seg_cs <= 8'b0000_0010; seg_data_0 <= seg_decode(disp[6]); end
                // BIT3 ← 分十位
                3'd2: begin seg_cs <= 8'b0000_0100; seg_data_0 <= seg_decode(disp[5]); end
                // BIT4 ← 分个位
                3'd3: begin seg_cs <= 8'b0000_1000; seg_data_0 <= seg_decode(disp[4]); end
                // BIT5 ← 秒十位
                3'd4: begin seg_cs <= 8'b0001_0000; seg_data_1 <= seg_decode(disp[3]); end
                // BIT6 ← 秒个位
                3'd5: begin seg_cs <= 8'b0010_0000; seg_data_1 <= seg_decode(disp[2]); end
                // BIT7 ← 10ms 十位
                3'd6: begin seg_cs <= 8'b0100_0000; seg_data_1 <= seg_decode(disp[1]); end
                // BIT8 (最右边) ← 10ms 个位
                3'd7: begin seg_cs <= 8'b1000_0000; seg_data_1 <= seg_decode(disp[0]); end
            endcase
        end
    // ================== 修改到此结束 ==================

endmodule