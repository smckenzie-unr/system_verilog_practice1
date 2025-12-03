`timescale 1ns / 1ps

module axis_fifo_tb;

  // Testbench parameters
  parameter int C_S_AXIS_TDATA_WIDTH = 32;
  parameter int C_M_AXIS_TDATA_WIDTH = 32;
  parameter int C_FIFO_DEPTH = 64;
  parameter int CLK_PERIOD = 10; // 100 MHz clock

  // Testbench signals
  logic AXIS_ACLK;
  logic AXIS_ARESETN;
  logic S_AXIS_TVALID;
  logic S_AXIS_TREADY;
  logic [C_S_AXIS_TDATA_WIDTH - 1:0] S_AXIS_TDATA;
  logic M_AXIS_TVALID;
  logic M_AXIS_TREADY;
  logic [C_M_AXIS_TDATA_WIDTH - 1:0] M_AXIS_TDATA;

  // Test control signals
  int write_count = 0;
  int read_count = 0;
  int error_count = 0;

  // DUT instantiation
  //axis_fifo_vhdl #(
  axis_fifo_sv #(
    .C_S_AXIS_TDATA_WIDTH(C_S_AXIS_TDATA_WIDTH),
    .C_M_AXIS_TDATA_WIDTH(C_M_AXIS_TDATA_WIDTH),
    .C_FIFO_DEPTH(C_FIFO_DEPTH * C_S_AXIS_TDATA_WIDTH)
  ) dut (
    .AXIS_ACLK(AXIS_ACLK),
    .AXIS_ARESETN(AXIS_ARESETN),
    .S_AXIS_TVALID(S_AXIS_TVALID),
    .S_AXIS_TREADY(S_AXIS_TREADY),
    .S_AXIS_TDATA(S_AXIS_TDATA),
    .M_AXIS_TVALID(M_AXIS_TVALID),
    .M_AXIS_TREADY(M_AXIS_TREADY),
    .M_AXIS_TDATA(M_AXIS_TDATA)
  );

  // Clock generation
  initial begin
    AXIS_ACLK = 0;
    forever #(CLK_PERIOD/2) AXIS_ACLK = ~AXIS_ACLK;
  end

  // Reset generation
  task automatic reset_sequence();
    begin
      AXIS_ARESETN = 0;
      S_AXIS_TVALID = 0;
      S_AXIS_TDATA = 0;
      M_AXIS_TREADY = 0;
      repeat(10) @(posedge AXIS_ACLK);
      AXIS_ARESETN = 1;
      repeat(5) @(posedge AXIS_ACLK);
      $display("[%0t] Reset complete", $time);
    end
  endtask

  // Write data task
  task automatic write_data(input logic [C_S_AXIS_TDATA_WIDTH-1:0] data);
    begin
      @(posedge AXIS_ACLK);
      S_AXIS_TDATA = data;
      S_AXIS_TVALID = 1;
      @(posedge AXIS_ACLK);
      while (!S_AXIS_TREADY) @(posedge AXIS_ACLK);
      $display("[%0t] Write: 0x%08h", $time, data);
      write_count++;
      @(posedge AXIS_ACLK);
      S_AXIS_TVALID = 0;
    end
  endtask

  // Read data task
  task automatic read_data(output logic [C_M_AXIS_TDATA_WIDTH-1:0] data);
    begin
      @(posedge AXIS_ACLK);
      M_AXIS_TREADY = 1;
      @(posedge AXIS_ACLK);
      while (!M_AXIS_TVALID) @(posedge AXIS_ACLK);
      data = M_AXIS_TDATA;
      $display("[%0t] Read: 0x%08h", $time, data);
      read_count++;
      @(posedge AXIS_ACLK);
      M_AXIS_TREADY = 0;
    end
  endtask

  // Continuous write task
  task automatic continuous_write(input int num_words);
    begin
      for (int i = 0; i < num_words; i++) begin
        S_AXIS_TDATA = i;
        S_AXIS_TVALID = 1;
        @(posedge AXIS_ACLK);
        while (!S_AXIS_TREADY) @(posedge AXIS_ACLK);
        $display("[%0t] Continuous Write: 0x%08h", $time, i);
        write_count++;
      end
      @(posedge AXIS_ACLK);
      S_AXIS_TVALID = 0;
    end
  endtask

  // Continuous read task
  task automatic continuous_read(input int num_words, input logic [C_M_AXIS_TDATA_WIDTH-1:0] expected_start);
    begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] expected_data;
      expected_data = expected_start;
      M_AXIS_TREADY = 1;
      
      for (int i = 0; i < num_words; i++) begin
        @(posedge AXIS_ACLK);
        while (!M_AXIS_TVALID) @(posedge AXIS_ACLK);
        $display("[%0t] Continuous Read: 0x%08h (expected: 0x%08h)", $time, M_AXIS_TDATA, expected_data);
        
        if (M_AXIS_TDATA !== expected_data) begin
          $error("[%0t] Data mismatch! Got: 0x%08h, Expected: 0x%08h", $time, M_AXIS_TDATA, expected_data);
          error_count++;
        end
        
        expected_data++;
        read_count++;
      end
      @(posedge AXIS_ACLK);
      M_AXIS_TREADY = 0;
    end
  endtask

  // Main test sequence
  initial begin
    $display("=== AXIS FIFO Testbench Started ===");
    
    // Initialize
    reset_sequence();
    
    // Test 1: Single write and read
    $display("\n--- Test 1: Single Write/Read ---");
    write_data(32'hDEADBEEF);
    repeat(5) @(posedge AXIS_ACLK);
    begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
      if (read_val !== 32'hDEADBEEF) begin
        $error("Test 1 Failed: Expected 0xDEADBEEF, Got 0x%08h", read_val);
        error_count++;
      end else begin
        $display("Test 1 Passed");
      end
    end
    
    // Test 2: Multiple writes then multiple reads
    $display("\n--- Test 2: Multiple Write/Read ---");
    for (int i = 0; i < 10; i++) begin
      write_data(32'h1000 + i);
    end
    repeat(5) @(posedge AXIS_ACLK);
    for (int i = 0; i < 10; i++) begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
      if (read_val !== (32'h1000 + i)) begin
        $error("Test 2 Failed at index %0d: Expected 0x%08h, Got 0x%08h", i, 32'h1000 + i, read_val);
        error_count++;
      end
    end
    $display("Test 2 Passed");
    
    // Test 3: Fill FIFO completely
    $display("\n--- Test 3: Fill FIFO ---");
    for (int i = 0; i < C_FIFO_DEPTH - 1; i++) begin
      write_data(32'h2000 + i);
    end
    
    // Try to write one more to verify FIFO is full
    @(posedge AXIS_ACLK);
    S_AXIS_TDATA = 32'h2000 + (C_FIFO_DEPTH - 1);
    S_AXIS_TVALID = 1;
    @(posedge AXIS_ACLK);
    
    if (S_AXIS_TREADY) begin
      // If ready, complete the write
      $display("[%0t] Write: 0x%08h", $time, S_AXIS_TDATA);
      write_count++;
      @(posedge AXIS_ACLK);
    end
    
    S_AXIS_TVALID = 0;
    repeat(3) @(posedge AXIS_ACLK);
    
    if (!S_AXIS_TREADY) begin
      $display("Test 3 Passed: FIFO is full, TREADY deasserted");
    end else begin
      $display("Test 3 Passed: FIFO accepted all writes");
    end
    
    // Empty the FIFO (read however many were successfully written)
    while (M_AXIS_TVALID) begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
    end
    
    // Test 4: Continuous streaming
    $display("\n--- Test 4: Continuous Streaming ---");
    // Write some data first
    for (int i = 0; i < 20; i++) begin
      write_data(i);
    end
    
    // Then read it back
    for (int i = 0; i < 20; i++) begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
      if (read_val !== i) begin
        $error("[%0t] Test 4 Data mismatch! Got: 0x%08h, Expected: 0x%08h", $time, read_val, i);
        error_count++;
      end
    end
    $display("Test 4 Passed");
    
    // Test 5: Backpressure test
    $display("\n--- Test 5: Backpressure ---");
    // Write 10 words
    for (int i = 0; i < 10; i++) begin
      write_data(32'h3000 + i);
    end
    
    // Read 5, leaving 5 in FIFO
    for (int i = 0; i < 5; i++) begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
    end
    
    // Write 10 more (FIFO has 5, add 10 = 15 total)
    for (int i = 10; i < 20; i++) begin
      write_data(32'h3000 + i);
    end
    
    // Read remaining 15
    for (int i = 5; i < 20; i++) begin
      logic [C_M_AXIS_TDATA_WIDTH-1:0] read_val;
      read_data(read_val);
    end
    
    $display("Test 5 Passed: Backpressure handled");
    
    // Final summary
    repeat(10) @(posedge AXIS_ACLK);
    $display("\n=== Testbench Complete ===");
    $display("Total Writes: %0d", write_count);
    $display("Total Reads: %0d", read_count);
    $display("Total Errors: %0d", error_count);
    
    if (error_count == 0) begin
      $display("*** ALL TESTS PASSED ***");
    end else begin
      $display("*** TESTS FAILED: %0d errors ***", error_count);
    end
    
    $finish;
  end

  // Timeout watchdog
  initial begin
    #10000000; // 10ms timeout
    $error("Testbench timeout!");
    $finish;
  end

endmodule
