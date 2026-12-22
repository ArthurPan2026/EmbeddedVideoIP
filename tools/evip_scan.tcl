proc select_mode {mode} {
  if {[regexp {^r([0-6]|[89]|1[0-5])_(.+)$} $mode -> rate mode_name]} {
    set seq [jtag sequence]
    $seq irshift -state IDLE -integer 6 3
    $seq drshift -state IDLE -integer 16 [expr {($rate << 12) | 0x5cb}]
    $seq run
    $seq delete
    after 25
    set mode $mode_name
  }
  set index [lsearch -exact {vga 720p60 1080p30 1080p60 480p5994_43 480p5994_169 576p50_43 576p50_169 720p50} $mode]
  set legacy [expr {$index < 0}]
  if {[regexp {^sdcolor([0-9]|1[01])$} $mode -> code]} {
    set index $code
    set legacy 0
  }
  if {$legacy} {set index [lsearch -exact {hpd_low clock_off 576p50 480p60} $mode]}
  if {$mode eq "maxN"} {set index 1}
  if {$mode eq "jitter"} {set index 0}
  if {$index < 0} {error "Unknown mode"}
  set select [jtag sequence]
  $select irshift -state IDLE -integer 6 3
  $select drshift -state IDLE -integer 16 [expr {$legacy ? (($index << 14) | 0x13a6) : (($index << 12) | 0x3a6)}]
  $select run
  $select delete
  # The SD reference restarts on a fixed 27 MHz clock. The production
  # sweep can switch PLLs, so leave more time before its first snapshot.
  after [expr {[string match sdcolor* $mode] ? 350 : ($legacy ? 500 : 375)}]
}
proc read_edid {} {
  set seq [jtag sequence]
  $seq irshift -state IDLE -integer 6 34
  $seq drshift -capture -tdi 0 2080
  for {set i 0} {$i<2} {incr i} {
    set val [lindex [$seq run -binary] 0]
    binary scan $val H* hex
    puts $::capture "DDC $hex"
  }
  $seq delete
}
proc snapshots {{interval 250}} {
set seq [jtag sequence]
$seq irshift -state IDLE -integer 6 2
$seq drshift -capture -tdi 0 640
$seq run
after 10
for {set i 0} {$i<3} {incr i} {
  set val [lindex [$seq run -binary] 0]
  binary scan $val i* words
  if {[lindex $words 0]!=0x210decaf} {error "Unexpected scan chain"}
  foreach w $words {puts -nonewline $::capture [format "%08x " [expr {$w & 0xffffffff}]]}
  puts $::capture ""
  if {$i<2} {after $interval}
}
$seq delete
}
proc acquire_image {argv} {
if {[llength $argv] && [lindex $argv 0] ne "-mode"} {
  targets -set -filter {name =~ "xc7z020*"}
  fpga -file [lindex $argv 0]
  after 1600
}
jtag targets -set -filter {name =~ "xc7z020*"}
if {[lindex $argv 1] in {-suite -audio}} {
  set first 1
  foreach {mode seconds} [lrange $argv 2 end] {
    if {!$first} {select_mode $mode}
    set first 0
    puts $::capture "STEP $mode $seconds"
    flush $::capture
    set legacy_scan [expr {$mode in {480p60 576p50 clock_off hpd_low}}]
    snapshots [expr {[lindex $argv 1] eq "-audio" ? 300 : ($seconds==0 && !$legacy_scan ? 100 : 250)}]
    if {$mode in {480p60 576p50}} {read_edid}
    if {$seconds>0} {
      after [expr {$seconds*1000}]
      if {$mode in {480p60 576p50}} {after 250}
      snapshots
    }
  }
} else {
  if {[lindex $argv 0] eq "-mode"} {select_mode [lindex $argv 1]}
  snapshots
}
}
connect
set capture stdout
if {[lindex $argv 0] eq "-batch"} {
  set rest [lrange $argv 1 end]
  while {[llength $rest]} {
    set count [lindex $rest 1]
    if {![string is integer -strict $count] || $count < 4 || $count+2 > [llength $rest]} {
      error "Bad image arguments"
    }
    set capture [open [lindex $rest 0] {WRONLY CREAT EXCL}]
    acquire_image [lrange $rest 2 [expr {$count+1}]]
    close $capture
    puts "FINISHED [lindex $rest 0] [clock milliseconds]"
    flush stdout
    set rest [lrange $rest [expr {$count+2}] end]
  }
} else {
  acquire_image $argv
}
disconnect
