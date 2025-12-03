


module axis_fifo_sv #(
    parameter int C_S_AXIS_TDATA_WIDTH = 32,
    parameter int C_M_AXIS_TDATA_WIDTH = 32,
    parameter int C_FIFO_DEPTH = 64
  )(
    input logic AXIS_ACLK,
    input logic AXIS_ARESETN,
    input logic S_AXIS_TVALID,
    output logic S_AXIS_TREADY,
    input logic [C_S_AXIS_TDATA_WIDTH - 1:0] S_AXIS_TDATA,
    output logic M_AXIS_TVALID,
    input logic M_AXIS_TREADY,
    output logic [C_M_AXIS_TDATA_WIDTH - 1:0] M_AXIS_TDATA
  );

  // Parameter validation
  initial begin
    assert (C_S_AXIS_TDATA_WIDTH >= 8 && C_S_AXIS_TDATA_WIDTH <= 128)
      else $error("C_S_AXIS_TDATA_WIDTH must be between 8 and 1024");
    assert (C_M_AXIS_TDATA_WIDTH >= 8 && C_M_AXIS_TDATA_WIDTH <= 1024)
      else $error("C_M_AXIS_TDATA_WIDTH must be between 8 and 1024");
    assert (C_FIFO_DEPTH >= 16 && C_FIFO_DEPTH <= 4096)
      else $error("C_FIFO_DEPTH must be between 16 and 4096");
  end

  // FIFO signals
  logic fifo_full;
  logic fifo_empty;
  logic fifo_wr_en;
  logic fifo_rd_en;
  logic fifo_wr_rst_busy;
  logic fifo_rd_rst_busy;
  logic axis_tvalid_delay;
  logic [C_M_AXIS_TDATA_WIDTH - 1:0] fifo_dout;

  // Connect outputs directly or through registered signals
  assign M_AXIS_TDATA = fifo_dout;  // Direct connection from FIFO
  assign M_AXIS_TVALID = ~fifo_empty && ~fifo_rd_rst_busy;
  assign S_AXIS_TREADY = ~fifo_full && ~fifo_wr_rst_busy;

  // Generate read/write enables based on AXI-Stream handshake
  assign fifo_wr_en = S_AXIS_TVALID && S_AXIS_TREADY;

  always_ff @(posedge AXIS_ACLK)
  begin
    if(AXIS_ARESETN == 1'b0) begin
      fifo_rd_en <= 1'b0;
      axis_tvalid_delay <= 1'b0;
    end else begin
      fifo_rd_en <= M_AXIS_TVALID & ~axis_tvalid_delay;
      axis_tvalid_delay <= M_AXIS_TVALID & ~M_AXIS_TREADY;
    end
  end

  xpm_fifo_sync #(
    .FIFO_MEMORY_TYPE   ("block"),
    .ECC_MODE           ("no_ecc"),
    .FIFO_WRITE_DEPTH   (C_FIFO_DEPTH),
    .WRITE_DATA_WIDTH   (C_S_AXIS_TDATA_WIDTH),
    .READ_DATA_WIDTH    (C_M_AXIS_TDATA_WIDTH),
    .READ_MODE          ("std"),
    .FIFO_READ_LATENCY  (1)
  ) fifo_inst (
    .rst        (~AXIS_ARESETN),
    .wr_clk     (AXIS_ACLK),
    .wr_en      (fifo_wr_en),
    .din        (S_AXIS_TDATA),
    .full       (fifo_full),
    .rd_en      (fifo_rd_en),
    .dout       (fifo_dout),
    .empty      (fifo_empty),
    .wr_rst_busy(fifo_wr_rst_busy),
    .rd_rst_busy(fifo_rd_rst_busy)
  );

endmodule
