# Run from a fresh Vivado 2025.2 Tcl console on Windows.
set interface_dir [file normalize [file dirname [info script]]]
set package_root [file dirname $interface_dir]
set sources $package_root/RTL_files/sources_1
set simulation $package_root/RTL_files/sim_1/new
set memory $package_root/Compiled_Assembly_Files
set mode play
if {[info exists snake_mode]} {set mode $snake_mode}
if {$mode ni {play selftest window design}} {error "Use play, selftest, window or design."}
if {[current_project -quiet] ne ""} {error "Start a fresh Vivado session, then source this file."}
set vivado_dir [file normalize $::env(XILINX_VIVADO)]
set project_name uBee_Snake
set work [file normalize [file join $package_root generated]]
if {[info exists snake_work]} {set work [file normalize $snake_work]}
foreach input [list $sources/bd/snake_system/snake_system.bd $sources/hdl/snake_system_wrapper.v $memory/imem.hex $memory/dmem.hex $simulation/tb_snake.sv $interface_dir/keyboard.cpp $package_root/IP/uBee_soc/component.xml] {
    if {![file exists $input]} {error "Missing file: $input"}
}
set original_dir [pwd]
set original_path $env(PATH)
try {
    file mkdir $work
    cd $work
    set project_dir [file join $work $project_name]
    if {[file exists $project_dir]} {
        set project_dir [file join $work ${project_name}_[clock seconds]]
    }
    create_project $project_name $project_dir -part xc7a100tcsg324-1
    set_property target_language Verilog [current_project]
    set_property ip_repo_paths [list $package_root/IP] [get_filesets sources_1]
    update_ip_catalog
    add_files [glob -directory $sources/new *.v]
    update_compile_order -fileset sources_1
    # Work on a private copy so Vivado can regenerate products and relocate memories.
    set bdroot $project_dir/$project_name.srcs/sources_1/bd
    file mkdir $bdroot
    file copy $sources/bd/snake_system $bdroot
    set bd $bdroot/snake_system/snake_system.bd
    add_files -norecurse $bd
    open_bd_design $bd
    set_property -dict [list CONFIG.IMEM_INIT_FILE $memory/imem.hex CONFIG.DMEM_INIT_FILE $memory/dmem.hex] [get_bd_cells uBee]
    validate_bd_design
    save_bd_design
    set_property synth_checkpoint_mode None [get_files snake_system.bd]
    generate_target all [get_files snake_system.bd]
    add_files $sources/hdl/snake_system_wrapper.v
    set_property top snake_system_wrapper [get_filesets sources_1]
    add_files -fileset sim_1 [list $simulation/tb_snake.sv $simulation/tb_peripherals.sv]
    set fs [get_filesets sim_1]
    set_property top tb_snake $fs
    set_property xsim.simulate.runtime 0ns $fs
    set_property -dict [list xsim.elaborate.xelab.more_options {-sv_lib dpi}] $fs
    update_compile_order -fileset sim_1
    puts "DESIGN_READY"
    if {$mode ne "design"} {
        set simdir $project_dir/$project_name.sim/sim_1/behav/xsim
        file mkdir $simdir
        cd $simdir
        set env(PATH) "$vivado_dir/tps/mingw/6.2.0/win64.o/nt/bin;$original_path"
        puts [exec $vivado_dir/bin/xsc.bat $interface_dir/keyboard.cpp 2>@1]
        cd $work
        if {$mode eq "selftest"} {set_property -dict [list xsim.simulate.xsim.more_options {-testplusarg SELFTEST}] $fs}
        if {$mode eq "window"} {set_property -dict [list xsim.simulate.xsim.more_options {-testplusarg WINDOW_TEST}] $fs}
        launch_simulation -noclean_dir
        run all
    }
} finally {
    cd $original_dir
    set env(PATH) $original_path
}

