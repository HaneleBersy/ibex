// Ibex rollback module
// This module compares two sets of core outputs. There is no hierarchy between cores anymore.
// In case of mismatch, both cores are rolled back
// to execute again the instruction.

module ibex_rollback_stage 
#(
  parameter int unsigned MismatchCounterLen = 3,
  parameter logic [MismatchCounterLen-1:0] MismatchCounterThreshold = '1
)
(
  input logic clk_i,
  input logic rst_ni,

  // Core's modus :
  // b01 split mode : independant core
  // b10 locked mode : main core, executes first
  // b11 locking mode : shadow core, executes after
  input lockstep_t csr_lockstep;

  // This core's EX output signals
  input logic core_out_i,

  // Other core's EX output signals
  input logic ext_core_out_i, 
  
  // Rollback lines
  input logic [1:0] ext_rb_trig_i, // rollback triggers from outside : either other core triggers rb or an external hw triggers rb
  output logic core_rb_trig_o, // internal rollback line

  // Log information
  // TODO log also:
  // - the erroneous instruction.
  // - the core's identificator.
  output logic [MismatchCounterLen-1:0] mismatch_cnt_o,
);

   // TODO add a Buffer. This Buffer can be used or bypassed.
   // It depends if the core is the locked main or the locked shadow.
   // Also if the core is split, then it does not need to use the buffer


    // Relevant Signals From Core Output
    typedef struct packed {
    logic                        instr_req;
    // logic [31:0]                 instr_addr;
    // logic                        data_req;
    // logic                        data_we;
    // logic [3:0]                  data_be;
    // logic [31:0]                 data_addr;
    // logic [31:0]                 data_wdata;
    // logic                        data_tag;
    // logic [4:0]                  rf_raddr_a;
    // logic [4:0]                  rf_raddr_b;
    // logic [4:0]                  rf_waddr_wb;
    // logic                        rf_we_wb;
    // logic [RegFileDataWidth-1:0] rf_wdata_wb;
    // logic [IC_NUM_WAYS-1:0]      ic_tag_req;
    // logic                        ic_tag_write;
    // logic [IC_INDEX_W-1:0]       ic_tag_addr;
    // logic [TagSizeECC-1:0]       ic_tag_wdata;
    // logic [IC_NUM_WAYS-1:0]      ic_data_req;
    // logic                        ic_data_write;
    // logic [IC_INDEX_W-1:0]       ic_data_addr;
    // logic [LineSizeECC-1:0]      ic_data_wdata;
    // logic                        ic_scr_key_req;
    // logic                        irq_pending;
    // crash_dump_t                 crash_dump;
    // logic                        double_fault_seen;
    // ibex_mubi_t                  core_busy;
    // cap_t                        rf_wcap_wb;
    } core_outputs_t;

    core_outputs_t outputs, ext_outputs;

    // Assign Main Outputs
    assign outputs.instr_req           = instr_req_i;
    // assign outputs.instr_addr          = main_instr_addr_i;
    // assign outputs.data_req            = main_data_req_i;
    // assign outputs.data_we             = main_data_we_i;
    // assign outputs.data_be             = main_data_be_i;
    // assign outputs.data_addr           = main_data_addr_i;
    // assign outputs.data_wdata          = main_data_wdata_i;
    // assign outputs.data_tag            = main_data_tag_i;
    // assign outputs.rf_raddr_a          = main_rf_raddr_a_i;
    // assign outputs.rf_raddr_b          = main_rf_raddr_b_i;
    // assign outputs.rf_waddr_wb         = main_rf_waddr_wb_i;
    // assign outputs.rf_we_wb            = main_rf_we_wb_i;
    // assign outputs.rf_wdata_wb         = main_rf_wdata_wb_i;
    // assign outputs.ic_tag_req          = main_ic_tag_req_i;
    // assign outputs.ic_tag_write        = main_ic_tag_write_i;
    // assign outputs.ic_tag_addr         = main_ic_tag_addr_i;
    // assign outputs.ic_tag_wdata        = main_ic_tag_wdata_i;
    // assign outputs.ic_data_req         = main_ic_data_req_i;
    // assign outputs.ic_data_write       = main_ic_data_write_i;
    // assign outputs.ic_data_addr        = main_ic_data_addr_i;
    // assign outputs.ic_data_wdata       = main_ic_data_wdata_i;
    // assign outputs.ic_scr_key_req      = main_ic_scr_key_req_i;
    // assign outputs.irq_pending         = main_irq_pending_i;
    // assign outputs.crash_dump          = main_crash_dump_i;
    // assign outputs.double_fault_seen   = main_double_fault_seen_i;
    // assign outputs.core_busy           = main_core_busy_i;
    // assign outputs.rf_wcap_wb          = main_rf_wcap_wb_i;

    // Assign Shadow Outputs
    assign ext_outputs.instr_req           = ext_instr_req_i;
    // assign ext_outputs.instr_addr          = shadow_instr_addr_i;
    // assign ext_outputs.data_req            = shadow_data_req_i;
    // assign ext_outputs.data_we             = shadow_data_we_i;
    // assign ext_outputs.data_be             = shadow_data_be_i;
    // assign ext_outputs.data_addr           = shadow_data_addr_i;
    // assign ext_outputs.data_wdata          = shadow_data_wdata_i;
    // assign ext_outputs.data_tag            = shadow_data_tag_i;
    // assign ext_outputs.rf_raddr_a          = shadow_rf_raddr_a_i;
    // assign ext_outputs.rf_raddr_b          = shadow_rf_raddr_b_i;
    // assign ext_outputs.rf_waddr_wb         = shadow_rf_waddr_wb_i;
    // assign ext_outputs.rf_we_wb            = shadow_rf_we_wb_i;
    // assign ext_outputs.rf_wdata_wb         = shadow_rf_wdata_wb_i;
    // assign ext_outputs.ic_tag_req          = shadow_ic_tag_req_i;
    // assign ext_outputs.ic_tag_write        = shadow_ic_tag_write_i;
    // assign ext_outputs.ic_tag_addr         = shadow_ic_tag_addr_i;
    // assign ext_outputs.ic_tag_wdata        = shadow_ic_tag_wdata_i;
    // assign ext_outputs.ic_data_req         = shadow_ic_data_req_i;
    // assign ext_outputs.ic_data_write       = shadow_ic_data_write_i;
    // assign ext_outputs.ic_data_addr        = shadow_ic_data_addr_i;
    // assign ext_outputs.ic_data_wdata       = shadow_ic_data_wdata_i;
    // assign ext_outputs.ic_scr_key_req      = shadow_ic_scr_key_req_i;
    // assign ext_outputs.irq_pending         = shadow_irq_pending_i;
    // assign ext_outputs.crash_dump          = shadow_crash_dump_i;
    // assign ext_outputs.double_fault_seen   = shadow_double_fault_seen_i;
    // assign ext_outputs.core_busy           = shadow_core_busy_i;
    // assign ext_outputs.rf_wcap_wb          = shadow_rf_wcap_wb_i;

    logic core_out_delayed;
    logic [7:0] core_out_fifo;

    // TODO: If this core is MAIN, delay its output signals, becaus it has to wait
    always_comb begin
        if(csr_lockstep.core_mode == 2'b01) begin
          case(csr_lockstep.lockstep_delay)
            3'b000: core_out_delayed = core_out_fifo [7];
            3'b001: core_out_delayed = core_out_fifo [6];
            3'b010: core_out_delayed = core_out_fifo [5];
            3'b011: core_out_delayed = core_out_fifo [4];
            3'b100: core_out_delayed = core_out_fifo [3];
            3'b101: core_out_delayed = core_out_fifo [2];
            3'b110: core_out_delayed = core_out_fifo [1];
            3'b111: core_out_delayed = core_out_fifo [0];
          endcase 
        end else begin
          // Bypass the fifo 
          core_out_delayed = core_out_fifo [7];
        end
      end

    // Move the FIFO. Fifo[i] becomes fifo [i+1]. Fifo[7] always takes the fresh input
    assign core_out_fifo[7] = core_out_i; 



    // TODO : handle reset 
    // TODO : synchronous ?

    /*
    * Compare main and shadow outputs
    */
    logic outputs_mismatch;

    always_ff @(posedge clk_i or negedge rst_ni) begin
      if(!rst_ni)
        outputs_mismatch <= 1'b0;
      else
        outputs_mismatch <= (core_out_delayed != ext_core_out_i);
    end
    
    /*
    * Update mismatch counter 
    */
    logic [MismatchCounterLen-1:0] mismatch_counter_local;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if(!rst_ni) begin
           mismatch_counter_local <= 0;
          end
        else begin
          if(outputs_mismatch == 1'b1 & core_rb_trig_o == 1'b0) begin
            mismatch_counter_local <= mismatch_counter_local + 1;
          end
          else begin
            mismatch_counter_local <= mismatch_counter_local;
          end
        end
    end

    /*
    * Update core rollback trigger :
    * If there is an output mismatch or an external rollback is asked,
    * the core rollback trigger is asserted.
    */
    always_ff @(posedge clk_i or negedge rst_ni) begin
      if(!rst_ni) begin
        core_rb_trig_o <= 1'b0;
        mismatch_cnt_o <= 'b0;
      end
      else begin
        if(outputs_mismatch == 1'b1 | |ext_rb_trig_i == 1'b1) begin
          core_rb_trig_o <= 1'b1;
          mismatch_cnt_o <= mismatch_counter_local;
        end
        else begin
         core_rb_trig_o <= 1'b0;
        end
      end
    end
endmodule
