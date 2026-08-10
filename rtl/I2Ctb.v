module I2Ctb;

// Clock and reset
reg clk;
reg rst;

// Shared I2C bus
wire sda;
pullup(sda);
wire scl;

//---------------- MASTER INPUTS ----------------//

reg start;
reg [7:0] num_bytes;
reg [6:0] addr;
reg rw;

reg tx_fifo_wr_en;
reg [7:0] tx_fifo_data;

reg rx_fifo_rd_en;

//---------------- MASTER OUTPUTS ----------------//

wire [7:0] rx_fifo_data_out;
wire [7:0] rx_data;

wire busy;
wire done;
wire ack_error;

//---------------- SLAVE INPUTS ----------------//

reg tx_fifo_wr_en_slave;
reg [7:0] tx_fifo_data_slave;

reg rx_fifo_rd_en_slave;

//---------------- SLAVE OUTPUTS ----------------//

wire [7:0] rx_fifo_data_out_slave;
wire busy_slave;
wire done_slave;
wire ack_error_slave;
reg [7:0]data;

i2c_master master(
    .clk(clk),
    .rst(rst),

    .start(start),
    .num_bytes(num_bytes),
    .addr(addr),
    .rw(rw),

    .tx_fifo_wr_en(tx_fifo_wr_en),
    .tx_fifo_data(tx_fifo_data),

    .rx_fifo_rd_en(rx_fifo_rd_en),
    .rx_fifo_data_out(rx_fifo_data_out),

    .rx_data(rx_data),

    .busy(busy),
    .done(done),
    .ack_error(ack_error),

    .sda(sda),
    .scl(scl)
);


i2c_slave slave(
    .clk(clk),
    .rst(rst),

    .sda(sda),
    .scl(scl),

    .rx_fifo_rd_en(rx_fifo_rd_en_slave),
    .rx_fifo_data_out(rx_fifo_data_out_slave),

    .tx_fifo_wr_en(tx_fifo_wr_en_slave),
    .tx_fifo_data(tx_fifo_data_slave),

    .busy(busy_slave),
    .done(done_slave),
    .ack_error(ack_error_slave)
);

always #10 clk=~clk;

initial 
begin

   addr=0;
   rw=0;
   tx_fifo_wr_en=0;
   tx_fifo_data=0;
   num_bytes = 1;
   rx_fifo_rd_en=0;

    tx_fifo_wr_en_slave=0;
    tx_fifo_data_slave=0;

    rx_fifo_rd_en_slave=0;
    data=0;

    clk = 0;
    rst = 1;
    #100;
    rst = 0;
   #20;
    @(negedge clk);
   tx_fifo_data = 8'h11;
   tx_fifo_wr_en = 1;

  @(posedge clk);   // FIFO samples wr_en=1 here
@(negedge clk);
   tx_fifo_wr_en = 0;

  


@(negedge clk);
addr  = 7'h55;
rw    = 0;
start = 1;

@(posedge clk);      // master samples start here
@(negedge clk);
start = 0;
wait(done_slave);
$display("%0t Slave done detected", $time);
wait(!done_slave);

//     $display("----- Before READ -----");
// $display("MASTER: state=%0d bit_count=%0d enable=%b sda_drive_low=%b",
//          master.state,
//          master.bit_count,
//          master.enable,
//          master.sda_drive_low);

// $display("SLAVE : state=%0d count=%0d sda_drive_low=%b",
//          slave.state,
//          slave.count,
//          slave.sda_drive_low);

  $display("%0t Slave done detected", $time);
   rx_fifo_rd_en_slave = 1;
   $display("TB=%b", rx_fifo_rd_en_slave);
$display("SLAVE=%b", slave.rx_fifo_rd_en);
   @(posedge clk);
   @(posedge clk);
   rx_fifo_rd_en_slave = 0;
   @(posedge clk);

data = rx_fifo_data_out_slave;

   if(data != 8'h11)
    $display("ERROR");
   else
    $display("PASS");



  @(negedge clk);
   tx_fifo_data_slave = 8'hFF;
   tx_fifo_wr_en_slave = 1;

   @(posedge clk);
   tx_fifo_wr_en_slave = 0;


   addr      = 7'h55;
    rw        = 1;
    
   
   start = 1;
   @(posedge clk);
   start = 0;
    wait(done);
    wait(!done);
   rx_fifo_rd_en = 1;
   @(posedge clk);
   @(posedge clk);
   rx_fifo_rd_en = 0;
   @(posedge clk);

   data = rx_fifo_data_out;

   if(data != 8'hFF)
    $display("ERROR");
   else
    $display("PASS");


#10000000;
   $display("Slave rxdata=%02h", slave.rxdata);
$display("Slave count=%0d", slave.count);
$display("Slave state=%0d", slave.state);
$finish;
end

initial
begin
 
    $dumpfile("i2c.vcd");
    $dumpvars(0,I2Ctb);
    // $monitor("%0t count=%0d sda=%b gotadd=%b",
    //      $time, slave.count, sda, slave.gotadd);
    //      $monitor("%t phase=%0d phase_tick=%b state=%0d",
    //      $time,
        //  master.phase,
        //  master.phase_tick,
        //  master.state);
end

always @(posedge clk) begin
    if (rx_fifo_rd_en_slave)
        $display("%0t TB: rd_slave asserted", $time);
end


endmodule 