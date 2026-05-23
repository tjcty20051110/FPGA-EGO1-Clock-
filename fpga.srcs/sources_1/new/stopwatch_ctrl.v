module stopwatch_ctrl(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] btn,
    input  wire [7:0] sw,
    output reg  [3:0] min_tens, min_ones,
    output reg  [3:0] sec_tens, sec_ones,
    output reg  [3:0] ms_tens,  ms_ones,
    output reg  [2:0] state,
    output reg  [1:0] lap_idx,
    output reg  [3:0] disp_min_tens, disp_min_ones,
    output reg  [3:0] disp_sec_tens, disp_sec_ones,
    output reg  [3:0] disp_ms_tens,  disp_ms_ones
);

    localparam ST_IDLE      = 3'd0;
    localparam ST_RUNNING   = 3'd1;
    localparam ST_STOPPED   = 3'd2;
    localparam ST_COUNTDOWN = 3'd3;
    localparam ST_CD_STOP   = 3'd4;
    localparam ST_LAP_VIEW  = 3'd5;

    reg [31:0] tick_cnt;
    wire       tick_10ms = (tick_cnt == 32'd999_999);
    reg [1:0]  lap_ptr;
    reg [1:0]  view_idx;
    reg [23:0] lap_mem [0:3];
    integer    i;

    // 100 Hz 滴答 (10 ms 分辨率)
    always @(posedge clk or negedge rst_n)
        if (!rst_n) tick_cnt <= 0;
        else        tick_cnt <= (tick_cnt >= 32'd999_999) ? 0 : tick_cnt + 1;

    // 8bit 二进制 -> 2 位 BCD
    function [7:0] bin8_to_bcd;
        input [7:0] v;
        begin
            bin8_to_bcd[3:0] = v % 10;
            bin8_to_bcd[7:4] = (v / 10) % 10;
        end
    endfunction

    // ================== 新增：位序反转 ==================
    // 物理 SW7~SW1 映射到逻辑 bit0~bit6
    // SW7(物理)=1 → 数值+1,  SW6(物理)=1 → 数值+2, ..., SW1(物理)=1 → 数值+64
    wire [6:0] sw_sec = {sw[1], sw[2], sw[3], sw[4], sw[5], sw[6], sw[7]};
    // ===================================================

    // 主状态机 + 计时器
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones} <= 24'd0;
            lap_ptr <= 0; view_idx <= 0;
            for (i=0; i<<4; i=i+1) lap_mem[i] <= 0;
        end else begin
            case (state)
                ST_IDLE: begin
                    {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones} <= 24'd0;
                    lap_ptr <= 0; view_idx <= 0;
                    if (btn[2]) begin                 // S2 启动
                        if (sw[0]) begin              // SW0=1: 倒计时模式
                            // ================== 修改：用反转后的 sw_sec ==================
                            {sec_tens, sec_ones} <= bin8_to_bcd({1'b0, sw_sec});
                            {min_tens, min_ones, ms_tens, ms_ones} <= 16'd0;
                            // ============================================================
                            state <= ST_COUNTDOWN;
                        end else begin
                            state <= ST_RUNNING;
                        end
                    end
                end

                ST_RUNNING: begin
                    if (tick_10ms) begin
                        if (ms_ones < 9) ms_ones <= ms_ones + 1;
                        else begin
                            ms_ones <= 0;
                            if (ms_tens < 9) ms_tens <= ms_tens + 1;
                            else begin
                                ms_tens <= 0;
                                if (sec_ones < 9) sec_ones <= sec_ones + 1;
                                else begin
                                    sec_ones <= 0;
                                    if (sec_tens < 5) sec_tens <= sec_tens + 1;
                                    else begin
                                        sec_tens <= 0;
                                        if (min_ones < 9) min_ones <= min_ones + 1;
                                        else begin
                                            min_ones <= 0;
                                            if (min_tens < 5) min_tens <= min_tens + 1;
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if (btn[0]) state <= ST_STOPPED;
                    if (btn[4] && lap_ptr < 3) begin
                        lap_mem[lap_ptr] <= {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones};
                        lap_ptr <= lap_ptr + 1;
                    end
                end

                ST_COUNTDOWN: begin
                    if (tick_10ms) begin
                        if (min_tens==0 && min_ones==0 && sec_tens==0 && 
                            sec_ones==0 && ms_tens==0 && ms_ones==0) begin
                            state <= ST_CD_STOP;
                        end
                        else begin
                            if (ms_ones > 0) 
                                ms_ones <= ms_ones - 1;
                            else begin
                                ms_ones <= 9;
                                if (ms_tens > 0)
                                    ms_tens <= ms_tens - 1;
                                else begin
                                    ms_tens <= 9;
                                    if (sec_ones > 0)
                                        sec_ones <= sec_ones - 1;
                                    else begin
                                        sec_ones <= 9;
                                        if (sec_tens > 0)
                                            sec_tens <= sec_tens - 1;
                                        else begin
                                            sec_tens <= 5;
                                            if (min_ones > 0)
                                                min_ones <= min_ones - 1;
                                            else begin
                                                min_ones <= 9;
                                                if (min_tens > 0)
                                                    min_tens <= min_tens - 1;
                                                else
                                                    state <= ST_CD_STOP;
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if (btn[0]) state <= ST_CD_STOP;
                end

                ST_CD_STOP: begin
                    if (btn[3]) state <= ST_IDLE;
                end

                ST_STOPPED: begin
                    if (btn[2]) state <= ST_RUNNING;
                    if (btn[1]) begin view_idx <= 0; state <= ST_LAP_VIEW; end
                    if (btn[3]) state <= ST_IDLE;
                end

                ST_LAP_VIEW: begin
                    if (btn[1]) begin
                        if (view_idx < lap_ptr) view_idx <= view_idx + 1;
                        else view_idx <= 0;
                    end
                    if (btn[3]) state <= ST_STOPPED;
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

    always @(*) begin
        if (state == ST_LAP_VIEW)
            {disp_min_tens,disp_min_ones,disp_sec_tens,disp_sec_ones,disp_ms_tens,disp_ms_ones} = lap_mem[view_idx];
        else
            {disp_min_tens,disp_min_ones,disp_sec_tens,disp_sec_ones,disp_ms_tens,disp_ms_ones} =
            {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones};
    end

    always @(posedge clk or negedge rst_n)
        if (!rst_n) lap_idx <= 0;
        else        lap_idx <= view_idx;

endmodule