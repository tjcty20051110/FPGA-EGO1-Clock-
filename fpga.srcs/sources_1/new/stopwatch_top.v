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
    wire [1:0] lap_idx;

    // 按键消抖
    key_debounce u_key (
        .clk       (sys_clk_in),
        .rst_n     (sys_rst_n),
        .btn_in    (btn_pin),
        .btn_pulse (btn_pulse)
    );

    // 秒表控制核心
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

    // 数码管驱动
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

    // LED 花样控制
    led_ctrl u_led (
        .clk   (sys_clk_in),
        .rst_n (sys_rst_n),
        .state (state),
        .led   (led_pin[7:0])
    );

    assign led_pin[15:8] = 8'b0;

endmodule
