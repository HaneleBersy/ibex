// Ibex rollback module
// This module compares two sets of core outputs. There is no hierarchy between cores anymore.
// In case of mismatch, both cores are rolled back
// to execute again the instruction.

module ibex_rollback_stage import ibex_pkg::*;
#(
  parameter int unsigned MismatchCounterLen = 3,
  parameter logic [MismatchCounterLen-1:0] MismatchCounterThreshold = '1
  // parameter int unsigned RegFileDataWidth = 32,
  // parameter bit RegFileECC = 1'b0

)
(
  input logic clk_i,
  input logic rst_ni,

  // Core's modus :
  // b01 split mode : independant core
  // b10 locked mode : main core, executes first
  // b11 locking mode : shadow core, executes after
  input lockstep_t csr_lockstep_i,

  // Core's output signals
  input logic                        instr_req_i,
  input logic [31:0]                 instr_addr_i,
  input logic                        data_req_i,
  input logic                        data_we_i,
  input logic [3:0]                  data_be_i,
  input logic [31:0]                 data_addr_i,
  input logic [31:0]                 data_wdata_i,
  input logic                        data_tag_i,
  input logic [4:0]                  rf_raddr_a_i,
  input logic [4:0]                  rf_raddr_b_i,
  input logic [4:0]                  rf_waddr_wb_i,
  input logic                        rf_we_wb_i,
  // input logic [RegFileDataWidth-1:0] rf_wdata_wb_i,
  // input logic [IC_NUM_WAYS-1:0]      ic_tag_req_i,
  input logic                        ic_tag_write_i,
  // input logic [IC_INDEX_W-1:0]       ic_tag_addr_i,
  // input logic [TagSizeECC-1:0]       ic_tag_wdata_i,
  // input logic [IC_NUM_WAYS-1:0]      ic_data_req_i,
  input logic                        ic_data_write_i,
  // input logic [IC_INDEX_W-1:0]       ic_data_addr_i,
  // input logic [LineSizeECC-1:0]      ic_data_wdata_i,
  input logic                        ic_scr_key_req_i,
  input logic                        irq_pending_i,
  input crash_dump_t                 crash_dump_i,
  input logic                        double_fault_seen_i,
  input ibex_mubi_t                  core_busy_i,
// input cap_t                        rf_wcap_wb_i,
  
  // External core's output signals
  input logic                        ext_instr_req_i,
  input logic [31:0]                 ext_instr_addr_i,
  input logic                        ext_data_req_i,
  input logic                        ext_data_we_i,
  input logic [3:0]                  ext_data_be_i,
  input logic [31:0]                 ext_data_addr_i,
  input logic [31:0]                 ext_data_wdata_i,
  input logic                        ext_data_tag_i,
  input logic [4:0]                  ext_rf_raddr_a_i,
  input logic [4:0]                  ext_rf_raddr_b_i,
  input logic [4:0]                  ext_rf_waddr_wb_i,
  input logic                        ext_rf_we_wb_i,
  // input logic [RegFileDataWidth-1:0] ext_rf_wdata_wb_i,
  // input logic [IC_NUM_WAYS-1:0]      ext_ic_tag_req_i,
  input logic                        ext_ic_tag_write_i,
  // input logic [IC_INDEX_W-1:0]       ext_ic_tag_addr_i,
  // input logic [TagSizeECC-1:0]       ext_ic_tag_wdata_i,
  // input logic [IC_NUM_WAYS-1:0]      ext_ic_data_req_i,
  input logic                        ext_ic_data_write_i,
  // input logic [IC_INDEX_W-1:0]       ext_ic_data_addr_i,
  // input logic [LineSizeECC-1:0]      ext_ic_data_wdata_i,
  input logic                        ext_ic_scr_key_req_i,
  input logic                        ext_irq_pending_i,
  input crash_dump_t                 ext_crash_dump_i,
  input logic                        ext_double_fault_seen_i,
  input ibex_mubi_t                  ext_core_busy_i,
// input cap_t                        ext_rf_wcap_wb_i,
  
  // Rollback lines
  input logic [1:0] ext_rb_trig_i, // rollback triggers from outside : either other core triggers rb or an external hw triggers rb
  output logic core_rb_trig_o, // internal rollback line

  // Log information
  // TODO log also:
  // - the erroneous instruction.
  // - the core's identificator.
  output logic [MismatchCounterLen-1:0] mismatch_cnt_o

  // Alerts
  // output logic                         alert_minor_o,
  // output logic                         alert_major_internal_o,
  // output logic                         alert_major_bus_o
);

   // TODO add a Buffer. This Buffer can be used or bypassed.
   // It depends if the core is the locked main or the locked shadow.
   // Also if the core is split, then it does not need to use the buffer


    // Core output signals
    typedef struct packed {
    logic                        instr_req;
    logic [31:0]                 instr_addr;
    logic                        data_req;
    logic                        data_we;
    logic [3:0]                  data_be;
    logic [31:0]                 data_addr;
    logic [31:0]                 data_wdata;
    logic                        data_tag;
    logic [4:0]                  rf_raddr_a;
    logic [4:0]                  rf_raddr_b;
    logic [4:0]                  rf_waddr_wb;
    logic                        rf_we_wb;
    // logic [RegFileDataWidth-1:0] rf_wdata_wb;
    // logic [IC_NUM_WAYS-1:0]      ic_tag_req;
    logic                        ic_tag_write;
    // logic [IC_INDEX_W-1:0]       ic_tag_addr;
    // logic [TagSizeECC-1:0]       ic_tag_wdata;
    // logic [IC_NUM_WAYS-1:0]      ic_data_req;
    logic                        ic_data_write;
    // logic [IC_INDEX_W-1:0]       ic_data_addr;
    // logic [LineSizeECC-1:0]      ic_data_wdata;
    logic                        ic_scr_key_req;
    logic                        irq_pending;
    crash_dump_t                 crash_dump;
    logic                        double_fault_seen;
    ibex_mubi_t                  core_busy;
    // cap_t                        rf_wcap_wb;
    } core_outputs_t;

    core_outputs_t outputs_i, outputs_delayed_i; // core's outputs and the delayed outputs
    core_outputs_t ext_outputs_i; // external core's outputs

    // Assign core outputs to the structure
    assign outputs_i.instr_req           = instr_req_i;
    assign outputs_i.instr_addr          = instr_addr_i;
    assign outputs_i.data_req            = data_req_i;
    assign outputs_i.data_we             = data_we_i;
    assign outputs_i.data_be             = data_be_i;
    assign outputs_i.data_addr           = data_addr_i;
    assign outputs_i.data_wdata          = data_wdata_i;
    assign outputs_i.data_tag            = data_tag_i;
    assign outputs_i.rf_raddr_a          = rf_raddr_a_i;
    assign outputs_i.rf_raddr_b          = rf_raddr_b_i;
    assign outputs_i.rf_waddr_wb         = rf_waddr_wb_i;
    assign outputs_i.rf_we_wb            = rf_we_wb_i;
    // assign outputs_i.rf_wdata_wb         = rf_wdata_wb_i;
    // assign outputs_i.ic_tag_req          = ic_tag_req_i;
    assign outputs_i.ic_tag_write        = ic_tag_write_i;
    // assign outputs_i.ic_tag_addr         = ic_tag_addr_i;
    // assign outputs_i.ic_tag_wdata        = ic_tag_wdata_i;
    // assign outputs_i.ic_data_req         = ic_data_req_i;
    assign outputs_i.ic_data_write       = ic_data_write_i;
    // assign outputs_i.ic_data_addr        = ic_data_addr_i;
    // assign outputs_i.ic_data_wdata       = ic_data_wdata_i;
    assign outputs_i.ic_scr_key_req      = ic_scr_key_req_i;
    assign outputs_i.irq_pending         = irq_pending_i;
    assign outputs_i.crash_dump          = crash_dump_i;
    assign outputs_i.double_fault_seen   = double_fault_seen_i;
    assign outputs_i.core_busy           = core_busy_i;
    // assign outputs_i.rf_wcap_wb          = rf_wcap_wb_i;

    // Assign external core outputs to the structure
    assign ext_outputs_i.instr_req           = ext_instr_req_i;
    assign ext_outputs_i.instr_addr          = ext_instr_addr_i;
    assign ext_outputs_i.data_req            = ext_data_req_i;
    assign ext_outputs_i.data_we             = ext_data_we_i;
    assign ext_outputs_i.data_be             = ext_data_be_i;
    assign ext_outputs_i.data_addr           = ext_data_addr_i;
    assign ext_outputs_i.data_wdata          = ext_data_wdata_i;
    assign ext_outputs_i.data_tag            = ext_data_tag_i;
    assign ext_outputs_i.rf_raddr_a          = ext_rf_raddr_a_i;
    assign ext_outputs_i.rf_raddr_b          = ext_rf_raddr_b_i;
    assign ext_outputs_i.rf_waddr_wb         = ext_rf_waddr_wb_i;
    assign ext_outputs_i.rf_we_wb            = ext_rf_we_wb_i;
    // assign ext_outputs_i.rf_wdata_wb         = ext_rf_wdata_wb_i;
    // assign ext_outputs_i.ic_tag_req          = ext_ic_tag_req_i;
    assign ext_outputs_i.ic_tag_write        = ext_ic_tag_write_i;
    // assign ext_outputs_i.ic_tag_addr         = ext_ic_tag_addr_i;
    // assign ext_outputs_i.ic_tag_wdata        = ext_ic_tag_wdata_i;
    // assign ext_outputs_i.ic_data_req         = ext_ic_data_req_i;
    assign ext_outputs_i.ic_data_write       = ext_ic_data_write_i;
    // assign ext_outputs_i.ic_data_addr        = ext_ic_data_addr_i;
    // assign ext_outputs_i.ic_data_wdata       = ext_ic_data_wdata_i;
    assign ext_outputs_i.ic_scr_key_req      = ext_ic_scr_key_req_i;
    assign ext_outputs_i.irq_pending         = ext_irq_pending_i;
    assign ext_outputs_i.crash_dump          = ext_crash_dump_i;
    assign ext_outputs_i.double_fault_seen   = ext_double_fault_seen_i;
    assign ext_outputs_i.core_busy           = ext_core_busy_i;
    // assign ext_outputs_i.rf_wcap_wb          = ext_rf_wcap_wb_i;

    core_outputs_t [7:0] outputs_fifo;
    
    // --- Manage FIFO --- //



    // --- Delay MAIN core outputs --- //
    // If the core mode is Main, then its outputs need to be delayed to synchronize
    // for the latter output mismatch detection.

    always_comb begin
        if(csr_lockstep_i.core_mode == 2'b01) begin
          case(csr_lockstep_i.lockstep_delay)
            3'b000: outputs_delayed_i = outputs_fifo [7];
            3'b001: outputs_delayed_i = outputs_fifo [6];
            3'b010: outputs_delayed_i = outputs_fifo [5];
            3'b011: outputs_delayed_i = outputs_fifo [4];
            3'b100: outputs_delayed_i = outputs_fifo [3];
            3'b101: outputs_delayed_i = outputs_fifo [2];
            3'b110: outputs_delayed_i = outputs_fifo [1];
            3'b111: outputs_delayed_i = outputs_fifo [0];
          endcase 
        end else begin
          // Bypass the fifo 
          outputs_delayed_i = outputs_fifo [7];
        end
      end

    // Move the FIFO. Fifo[i] becomes fifo [i+1]. Fifo[7] always takes the fresh input
    assign outputs_fifo [7] = outputs_i;
    for (genvar i = 0; i < 7; i++) begin : g_instr_req_int_fifo
      always_ff @(posedge clk_i or negedge rst_ni) begin
        if(!rst_ni) begin
          outputs_fifo[i] <= 'b0;
        end else begin
            outputs_fifo[i] <= outputs_fifo[i+1];
        end
      end
    end
    // --- Assess output mismatch --- //
    // Combinational logic for the outputs mismatch.
    // As soon as, either the core or the external core's outputs change,
    // the output mismatch line is evaluated.

    logic outputs_mismatch;
    assign outputs_mismatch = (ext_outputs_i != outputs_delayed_i);
    
    
    // --- Trigger a core rollback --- //
    //
    // A core rollback can only be triggered if rb_en of the csr_lockstep_i is asserted.
    // To trigger a core rollback, the core's mode must also be accounted for :
    //
    // -> Split :
    // trigger only a rb if any of the external rollback triggers are asserted.
    //
    // -> Main :
    // trigger a rb if outputs mismatch and the mismatch counter is below the csr_lockstep.mismatch_cnt.
    // trigger a rb if any of the external rollback triggers are asserted.
    //
    // -> Shadow :
    // trigger only a rb if any of the external rollback triggers are asserted.

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if(!rst_ni) begin
          core_rb_trig_o <= 1'b0;
          end
        else begin
          if(csr_lockstep_i.rb_en == 1'b1) begin
            if(|ext_rb_trig_i == 1'b1) begin
              core_rb_trig_o <= 1'b1;
            end else if(csr_lockstep_i.core_mode == 2'b01) begin
              if(mismatch_counter_local < csr_lockstep_i.mismatch_cnt) begin
                if(outputs_mismatch == 1'b1) begin
                  core_rb_trig_o <= 1'b1;

                end else begin 
                  core_rb_trig_o <= 1'b0;
                end
              end else begin
                // don't rollback, rather trigger the alarms
                core_rb_trig_o <= 1'b0;
              end
            end else begin
              core_rb_trig_o <= 1'b0;
            end
          end
        end
      end
    
    // --- Output mismatch counter value --- //
    // If there are output mismatches, the mismatch counter value is outputted.
    // This is helpful for tracing errors and almost necessary for ASIL-D safety goals.
    assign mismatch_cnt_o = outputs_mismatch ? mismatch_counter_local : 'b0;
    

    // --- Update mismatch counter --- //
    // The mismatch counter is active only if the core mode is main.
    // It synchronizes the counting of how many mismatches there are for a given instruction.
    logic [MismatchCounterLen-1:0] mismatch_counter_local;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if(!rst_ni) begin
           mismatch_counter_local <= 0;
          end
        else begin
          if(csr_lockstep_i.core_mode == 2'b01) begin
            if(outputs_mismatch == 1'b1 & mismatch_counter_local < csr_lockstep_i.mismatch_cnt) begin
              mismatch_counter_local <= mismatch_counter_local + 1;
            end else begin
              mismatch_counter_local <= mismatch_counter_local;
            end
          end else begin
            mismatch_counter_local <= 'b0;
          end
        end
    end
endmodule
