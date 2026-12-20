# Timing constraints for main_chronometer (Quartus TimeQuest / SDC).
# H is the board's 50 MHz oscillator (FCLK generic default).
create_clock -name H -period 20.000 [get_ports {H}]
derive_clock_uncertainty

# Switches and buttons are asynchronous: they go through sync2 / debounce,
# so there is no timing relationship to check on these inputs.
set_false_path -from [get_ports {RAZN LOADN UP_DOWN ON_OFF MEM}]

# Pin assignments (which FPGA pin drives each segment, switch and button)
# go in the Quartus .qsf file and depend on the board; they are not in
# this repository.
