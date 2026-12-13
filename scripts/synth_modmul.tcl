read_verilog -sv rtl/mlkem_pkg.sv
read_verilog -sv rtl/ntt_modmul.sv
read_verilog -sv fpga/modmul_timing_top.sv
read_xdc fpga/timing.xdc

synth_design -top modmul_timing_top -part xc7a100tfgg676-1 -mode out_of_context

report_timing_summary -file results/modmul_synth_timing.rpt
report_utilization    -file results/modmul_synth_util.rpt

opt_design
place_design
route_design
report_timing_summary -file results/modmul_impl_timing.rpt
report_utilization    -file results/modmul_impl_util.rpt