# EGO1 FPGA 多功能秒表

基于 **Xilinx Artix-7 (XC7A35T-1CSG324C)** 的 Verilog 数字秒表设计，运行在依元素 **EGO1** 口袋实验平台上。

---

## 一、主要功能

| 功能 | 说明 |
|:---|:---|
| **正计时秒表** | 分辨率 **10 ms**，范围 `00.00.00 ~ 59.59.99`，S2 启动/继续，S0 停止 |
| **倒计时定时器** | 通过拨码开关 SW6~0 预设 **0~127 秒**（二进制权重），S2 启动，到 0 自动停止 |
| **跑圈 (Lap)** | 计时中按 **S4** 记录当前时间（最多 **6 组**），计时结束后按 **S1** 逐条查阅 |
| **LED 状态指示** | 流水灯（计时中）、全亮（停止）、闪烁（倒计时）、交替亮（结束） |
| **软复位** | **S3** 退出查看 / 复位清零；硬件 **RESET** 全局复位 |

---

## 二、文件结构

```

fpga/
├── fpga.srcs/
│   └── sources_1/new/
│       ├── stopwatch_top.v      // 顶层模块
│       ├── key_debounce.v       // 按键消抖
│       ├── stopwatch_ctrl.v     // 秒表控制状态机（核心）
│       ├── seg_driver.v         // 8位数码管动态扫描
│       └── led_control.v        // LED0~7 花样控制
├── fpga.runs/
│   ├── synth_1/                 // 综合结果
│   └── impl_1/                  // 实现结果
├── fpga.sim/
│   └── sim_1/behav/xsim/        // 行为仿真文件
├── fpga.xpr                     // Vivado 工程文件
├── EGo1.xdc                     // EGO1 引脚约束
└── README.md                    // 项目说明文档

```

---

## 三、按键与开关定义

| 按键/开关 | 引脚 | 功能 |
|:---|:---|:---|
| **RESET** (S6) | P15 | 硬件全局复位（低电平有效） |
| **S0** (PB0) | R11 | 停止计时 / 强制结束倒计时 |
| **S1** (PB1) | R17 | 查看跑圈（下一条） |
| **S2** (PB2) | R15 | **启动 / 继续** |
| **S3** (PB3) | V1  | 退出查看 / 软复位 |
| **S4** (PB4) | U4  | **跑圈**（记录当前时间，不停止） |
| **SW7** | P5 | 模式选择：`0`=正计时秒表，`1`=倒计时 |
| **SW6~SW0** | P4,P3,P2,R2,M4,N4,R1 | 二进制秒数输入（SW7=1, SW6=2, ..., SW1=64） |

---

## 四、上板使用指南

### 1. 正计时秒表
- **SW0 = OFF**（拨到远离数字侧 / 低电平）。
- 按 **S2**，数码管从左到右显示 `状态-分-秒-10ms`，LED0~7 **流水跑动**。
- 按 **S0** 停止，LED **全亮**；停止后按 **S2** 可继续。

### 2. 跑圈功能
- **计时中**按 **S4**，当前时间被记录（最多 **6 组**），计时不中断。
- **停止后**按 **S1** 进入 **查看跑圈** 模式：数码管左侧显示 `L` + 圈号，右侧显示该圈时间。
- 再按 **S1** 切换下一条；按 **S3** 退出查看。

### 3. 倒计时定时器
- **SW7 = ON**（拨到靠近数字 "0" 侧 / 高电平）。
- 用 **SW6~SW0** 拨出二进制秒数（例如 SW7=on, SW6=off, SW5=on... 表示 1+4+...）。
- 按 **S2** 启动，数码管从设定值 **递减** 到 `00.00.00`，期间 LED **闪烁**。
- 到 0 后自动停止，LED 变为 **交替亮**；也可按 **S0** 中途强制停止。
- 结束后按 **S3** 复位。

---

## 五、完整源代码

### 1. 顶层模块 `stopwatch_top.v`
```verilog
module stopwatch_top(
    input  wire       sys_clk_in,      // P17, 100 MHz
    input  wire       sys_rst_n,       // P15, 低电平复位
    input  wire [4:0] btn_pin,         // S0~S4
    input  wire [7:0] sw_pin,          // SW0~SW7
    output wire [15:0]led_pin,         // LED0~LED15
    output wire [7:0] seg_cs_pin,      // 8 位位选
    output wire [7:0] seg_data_0_pin,  // 左 4 位段选
    output wire [7:0] seg_data_1_pin   // 右 4 位段选
);

    wire [4:0] btn_pulse;
    wire [3:0] min_tens, min_ones, sec_tens, sec_ones, ms_tens, ms_ones;
    wire [3:0] d_min_tens, d_min_ones, d_sec_tens, d_sec_ones, d_ms_tens, d_ms_ones;
    wire [2:0] state;
    wire [2:0] lap_idx;

    key_debounce u_key (
        .clk       (sys_clk_in),
        .rst_n     (sys_rst_n),
        .btn_in    (btn_pin),
        .btn_pulse (btn_pulse)
    );

    stopwatch_ctrl u_ctrl (
        .clk        (sys_clk_in),
        .rst_n      (sys_rst_n),
        .btn        (btn_pulse),
        .sw         (sw_pin),
        .min_tens   (min_tens),   .min_ones   (min_ones),
        .sec_tens   (sec_tens),   .sec_ones   (sec_ones),
        .ms_tens    (ms_tens),    .ms_ones    (ms_ones),
        .state      (state),
        .lap_idx    (lap_idx),
        .disp_min_tens(d_min_tens), .disp_min_ones(d_min_ones),
        .disp_sec_tens(d_sec_tens), .disp_sec_ones(d_sec_ones),
        .disp_ms_tens (d_ms_tens),  .disp_ms_ones (d_ms_ones)
    );

    seg_driver u_seg (
        .clk          (sys_clk_in),
        .rst_n        (sys_rst_n),
        .min_tens     (d_min_tens), .min_ones     (d_min_ones),
        .sec_tens     (d_sec_tens), .sec_ones     (d_sec_ones),
        .ms_tens      (d_ms_tens),  .ms_ones      (d_ms_ones),
        .lap_idx      (lap_idx),
        .state        (state),
        .seg_cs       (seg_cs_pin),
        .seg_data_0   (seg_data_0_pin),
        .seg_data_1   (seg_data_1_pin)
    );

    led_ctrl u_led (
        .clk   (sys_clk_in),
        .rst_n (sys_rst_n),
        .state (state),
        .led   (led_pin[7:0])
    );

    assign led_pin[15:8] = 8'b0;

endmodule
```

### 2. 按键消抖 `key_debounce.v`

```verilog
module key_debounce(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] btn_in,
    output reg  [4:0] btn_pulse
);

    reg [4:0] btn_d0, btn_d1, btn_stable;
    reg [20:0] cnt;
    reg  busy;
    reg [4:0] btn_latched;
    wire [4:0] btn_change = btn_d1 ^ btn_stable;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            btn_d0 <= 5'b0; btn_d1 <= 5'b0; btn_stable <= 5'b0;
            cnt <= 0; busy <= 0; btn_pulse <= 5'b0;
            btn_latched <= 5'b0;
        end else begin
            btn_d0 <= btn_in;
            btn_d1 <= btn_d0;

            if (busy) begin
                btn_latched <= btn_latched | btn_d1;
                if (cnt == 21'd2_000_000) begin
                    busy <= 0;
                    btn_pulse <= btn_latched & ~btn_stable;
                    btn_stable <= btn_latched;
                    btn_latched <= 5'b0;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end else if (|btn_change) begin
                busy <= 1;
                cnt <= 0;
                btn_latched <= btn_d1;
            end else begin
                btn_pulse <= 5'b0;
            end
        end
    end

endmodule
```

### 3. 秒表控制核心 `stopwatch_ctrl.v`

```verilog
module stopwatch_ctrl(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] btn,
    input  wire [7:0] sw,
    output reg  [3:0] min_tens, min_ones,
    output reg  [3:0] sec_tens, sec_ones,
    output reg  [3:0] ms_tens,  ms_ones,
    output reg  [2:0] state,
    output reg  [2:0] lap_idx,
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
    reg [2:0]  lap_ptr;
    reg [2:0]  view_idx;
    reg [23:0] lap_mem [0:5];
    integer    i;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) tick_cnt <= 0;
        else        tick_cnt <= (tick_cnt >= 32'd999_999) ? 0 : tick_cnt + 1;

    function [7:0] bin8_to_bcd;
        input [7:0] v;
        begin
            bin8_to_bcd[3:0] = v % 10;
            bin8_to_bcd[7:4] = (v / 10) % 10;
        end
    endfunction

    wire [6:0] sw_sec = {sw[1], sw[2], sw[3], sw[4], sw[5], sw[6], sw[7]};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones} <= 24'd0;
            lap_ptr <= 0; view_idx <= 0;
            for (i=0; i < 6; i=i+1) lap_mem[i] <= 0;
        end else begin
            case (state)
                ST_IDLE: begin
                    {min_tens,min_ones,sec_tens,sec_ones,ms_tens,ms_ones} <= 24'd0;
                    lap_ptr <= 0; view_idx <= 0;
                    if (btn[2]) begin
                        if (sw[0]) begin
                            {sec_tens, sec_ones} <= bin8_to_bcd({1'b0, sw_sec});
                            {min_tens, min_ones, ms_tens, ms_ones} <= 16'd0;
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
                    if (btn[4] && lap_ptr < 6) begin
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
                        if (view_idx + 1 < lap_ptr)
                            view_idx <= view_idx + 1;
                        else
                            view_idx <= 0;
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
```

### 4. 数码管驱动 `seg_driver.v`

```verilog
module seg_driver(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [3:0] min_tens, min_ones,
    input  wire [3:0] sec_tens, sec_ones,
    input  wire [3:0] ms_tens,  ms_ones,
    input  wire [2:0] lap_idx,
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
        disp[6] = lap_idx;
        disp[5] = min_tens;  disp[4] = min_ones;
        disp[3] = sec_tens;  disp[2] = sec_ones;
        disp[1] = ms_tens;   disp[0] = ms_ones;
    end

    // BIT1~BIT8 从左到右对应 disp[7]~disp[0]
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin seg_cs <= 8'b0; seg_data_0 <= 8'b0; seg_data_1 <= 8'b0; end
        else begin
            seg_cs <= 8'b0;
            case (scan_cnt)
                3'd0: begin seg_cs <= 8'b0000_0001; seg_data_0 <= seg_decode(disp[7]); end // BIT1
                3'd1: begin seg_cs <= 8'b0000_0010; seg_data_0 <= seg_decode(disp[6]); end // BIT2
                3'd2: begin seg_cs <= 8'b0000_0100; seg_data_0 <= seg_decode(disp[5]); end // BIT3
                3'd3: begin seg_cs <= 8'b0000_1000; seg_data_0 <= seg_decode(disp[4]); end // BIT4
                3'd4: begin seg_cs <= 8'b0001_0000; seg_data_1 <= seg_decode(disp[3]); end // BIT5
                3'd5: begin seg_cs <= 8'b0010_0000; seg_data_1 <= seg_decode(disp[2]); end // BIT6
                3'd6: begin seg_cs <= 8'b0100_0000; seg_data_1 <= seg_decode(disp[1]); end // BIT7
                3'd7: begin seg_cs <= 8'b1000_0000; seg_data_1 <= seg_decode(disp[0]); end // BIT8
            endcase
        end

endmodule
```

### 5. LED 控制 `led_ctrl.v`

```verilog
module led_ctrl(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [2:0] state,
    output reg  [7:0] led
);

    localparam ST_IDLE      = 3'd0;
    localparam ST_RUNNING   = 3'd1;
    localparam ST_STOPPED   = 3'd2;
    localparam ST_COUNTDOWN = 3'd3;
    localparam ST_CD_STOP   = 3'd4;
    localparam ST_LAP_VIEW  = 3'd5;

    reg [24:0] cnt;
    reg [2:0]  shift;
    reg        blink;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            cnt   <= 0;
            shift <= 0;
            blink <= 0;
        end else if (cnt >= 25'd24_999_999) begin
            cnt   <= 0;
            shift <= shift + 1'b1;
            blink <= ~blink;
        end else begin
            cnt <= cnt + 1'b1;
        end

    always @(*) begin
        case (state)
            ST_IDLE:      led = 8'b0000_0000;
            ST_RUNNING:   led = (8'b1 << shift);
            ST_STOPPED:   led = 8'b1111_1111;
            ST_COUNTDOWN: led = {8{blink}};
            ST_CD_STOP:   led = 8'b1010_1010;
            ST_LAP_VIEW:  led = 8'b1111_0000;
            default:      led = 8'b0000_0000;
        endcase
    end

endmodule
```

### 6. 引脚约束 `EGo1.xdc`

```tcl
## 系统时钟 & 复位
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33} [get_ports sys_clk_in]
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports sys_rst_n]

## 5 个通用按键 (S0~S4)
set_property -dict {PACKAGE_PIN R11 IOSTANDARD LVCMOS33} [get_ports {btn_pin[0]}]
set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVCMOS33} [get_ports {btn_pin[1]}]
set_property -dict {PACKAGE_PIN R15 IOSTANDARD LVCMOS33} [get_ports {btn_pin[2]}]
set_property -dict {PACKAGE_PIN V1  IOSTANDARD LVCMOS33} [get_ports {btn_pin[3]}]
set_property -dict {PACKAGE_PIN U4  IOSTANDARD LVCMOS33} [get_ports {btn_pin[4]}]

## 8 个拨码开关 (SW0~SW7)
set_property -dict {PACKAGE_PIN P5 IOSTANDARD LVCMOS33} [get_ports {sw_pin[0]}]
set_property -dict {PACKAGE_PIN P4 IOSTANDARD LVCMOS33} [get_ports {sw_pin[1]}]
set_property -dict {PACKAGE_PIN P3 IOSTANDARD LVCMOS33} [get_ports {sw_pin[2]}]
set_property -dict {PACKAGE_PIN P2 IOSTANDARD LVCMOS33} [get_ports {sw_pin[3]}]
set_property -dict {PACKAGE_PIN R2 IOSTANDARD LVCMOS33} [get_ports {sw_pin[4]}]
set_property -dict {PACKAGE_PIN M4 IOSTANDARD LVCMOS33} [get_ports {sw_pin[5]}]
set_property -dict {PACKAGE_PIN N4 IOSTANDARD LVCMOS33} [get_ports {sw_pin[6]}]
set_property -dict {PACKAGE_PIN R1 IOSTANDARD LVCMOS33} [get_ports {sw_pin[7]}]

## LED0~LED7 (高电平点亮)
set_property -dict {PACKAGE_PIN F6 IOSTANDARD LVCMOS33} [get_ports {led_pin[0]}]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS33} [get_ports {led_pin[1]}]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS33} [get_ports {led_pin[2]}]
set_property -dict {PACKAGE_PIN J4 IOSTANDARD LVCMOS33} [get_ports {led_pin[3]}]
set_property -dict {PACKAGE_PIN H4 IOSTANDARD LVCMOS33} [get_ports {led_pin[4]}]
set_property -dict {PACKAGE_PIN J3 IOSTANDARD LVCMOS33} [get_ports {led_pin[5]}]
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS33} [get_ports {led_pin[6]}]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVCMOS33} [get_ports {led_pin[7]}]

## 数码管位选 (高电平有效)
set_property -dict {PACKAGE_PIN G2 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[0]}]
set_property -dict {PACKAGE_PIN C2 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[1]}]
set_property -dict {PACKAGE_PIN C1 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[2]}]
set_property -dict {PACKAGE_PIN H1 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[3]}]
set_property -dict {PACKAGE_PIN G1 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[4]}]
set_property -dict {PACKAGE_PIN F1 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[5]}]
set_property -dict {PACKAGE_PIN E1 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[6]}]
set_property -dict {PACKAGE_PIN G6 IOSTANDARD LVCMOS33} [get_ports {seg_cs_pin[7]}]

## 数码管段选 - 左 4 位 (seg_data_0_pin[7:0] -> {DP,G,F,E,D,C,B,A})
set_property -dict {PACKAGE_PIN B4 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[0]}]
set_property -dict {PACKAGE_PIN A4 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[1]}]
set_property -dict {PACKAGE_PIN A3 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[2]}]
set_property -dict {PACKAGE_PIN B1 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[3]}]
set_property -dict {PACKAGE_PIN A1 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[4]}]
set_property -dict {PACKAGE_PIN B3 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[5]}]
set_property -dict {PACKAGE_PIN B2 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[6]}]
set_property -dict {PACKAGE_PIN D5 IOSTANDARD LVCMOS33} [get_ports {seg_data_0_pin[7]}]

## 数码管段选 - 右 4 位 (seg_data_1_pin[7:0])
set_property -dict {PACKAGE_PIN D4 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[0]}]
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[1]}]
set_property -dict {PACKAGE_PIN D3 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[2]}]
set_property -dict {PACKAGE_PIN F4 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[3]}]
set_property -dict {PACKAGE_PIN F3 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[4]}]
set_property -dict {PACKAGE_PIN E2 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[5]}]
set_property -dict {PACKAGE_PIN D2 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[6]}]
set_property -dict {PACKAGE_PIN H2 IOSTANDARD LVCMOS33} [get_ports {seg_data_1_pin[7]}]
```

---

## 六、Vivado 工程配置要点

1. **器件型号**：`xc7a35tcsg324-1`
2. **顶层模块**：`stopwatch_top`
3. **综合策略**：Vivado Synthesis Defaults
4. **实现策略**：Vivado Implementation Defaults
5. **生成 Bitstream** 后通过 Hardware Manager 下载

---

## 七、项目备注

- **平台**：依元素 EGO1 (Xilinx Artix-7 XC7A35T)
- **时钟**：100 MHz (P17)
- **复位**：低电平有效 (P15)
- **分辨率**：10 ms (100 Hz)
- **倒计时范围**：0 ~ 127 秒（通过 SW7~SW1 二进制输入）

> 提示：拨码开关 **靠近数字标称端** 输出高电平 '1'。倒计时模式下 SW7 必须拨到 ON（高电平）。
