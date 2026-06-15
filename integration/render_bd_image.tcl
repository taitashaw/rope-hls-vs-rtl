# render_bd_image.tcl - export the real block-design layout to PDF. write_bd_layout
# requires the GUI engine, so start_gui is used (run under xvfb-run for a display).
open_project build/integration_prj/rope_integration.xpr
open_bd_design [get_files rope_integration.bd]
start_gui
write_bd_layout -force -format pdf docs/img/integrated_block_design.pdf
stop_gui
