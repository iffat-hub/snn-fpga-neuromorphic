set hw_ila [lindex [get_hw_ilas] 0]
set output_dir "C:/ila_captures"
file mkdir $output_dir
set_property CONTROL.TRIGGER_POSITION 50 $hw_ila
set_property TRIGGER_COMPARE_VALUE eq1'b1 \
    [get_hw_probes slow_tick -of_objects $hw_ila]

puts "Starting capture loop"
for {set i 0} {$i < 50} {incr i} {
    puts "=== Arming capture $i ==="
    run_hw_ila $hw_ila
    wait_on_hw_ila $hw_ila
    upload_hw_ila_data $hw_ila
    set ila_data [lindex [get_hw_ila_datas] 0]
    set ts [clock milliseconds]
    set fname "$output_dir/cap_[format %03d $i]_${ts}.csv"
    write_hw_ila_data -force -csv_file $fname $ila_data
    puts "Saved: $fname"
}