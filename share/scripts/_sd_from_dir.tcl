# FERPECT: use a folder of the computer as SD card (or hard disk) of the MSX.
#
# openMSX only takes an image file for an SD card. 'sd_from_dir' builds such
# an image from a folder: a Nextor FAT16 partition, big enough for the folder,
# with the files of the folder in it, and inserts it. 'sd_to_dir' copies the
# files of the card back to a folder.

namespace eval sd_from_dir {

# card -> folder it was made from
variable source_dir
array set source_dir {}

# The biggest FAT16 partition that 'diskmanipulator' creates.
variable max_mb 2000

proc image_dir {} {
	set dir [file normalize $::env(OPENMSX_USER_DATA)/../sd_from_dir]
	file mkdir $dir
	return $dir
}

# All cards and hard disks of the machine: hda, hdb, ...
proc cards {} {
	set result [list]
	foreach c {a b c d e f g h i j k l m n o p q r s t u v w x y z} {
		if {[info commands hd$c] ne ""} {lappend result hd$c}
	}
	return $result
}

# Size that the files of 'dir' take on a FAT volume, in bytes. Every file
# and every subfolder takes whole clusters; 32kB is the biggest cluster of
# the volumes that are created here, so this is never too low.
proc dir_size {dir} {
	set cluster 32768
	set total 0
	set count 0
	foreach f [glob -nocomplain -directory $dir -- * .*] {
		set tail [file tail $f]
		if {$tail eq "." || $tail eq ".."} continue
		if {[file isdirectory $f]} {
			lassign [dir_size $f] t c
			incr total [expr {$t + $cluster}]
			incr count $c
		} elseif {[file isfile $f]} {
			set s [file size $f]
			incr total [expr {(($s + $cluster - 1) / $cluster) * $cluster}]
			incr count
		}
	}
	return [list $total $count]
}

# 'diskmanipulator' gives the partition type 0x0E (FAT16, LBA). The Nextor
# kernel of the MegaFlashROM SCC+ SD (2013) doesn't know that type and then
# gives the card no drive letter. Type 0x06 (FAT16) is right for a partition
# of this size and all Nextor kernels take it.
proc fix_partition_type {image} {
	set f [open $image r+]
	fconfigure $f -translation binary
	seek $f 450
	binary scan [read $f 1] cu type
	if {$type == 0x0E} {
		seek $f 450
		puts -nonewline $f [binary format c 0x06]
	}
	close $f
}

set_help_text sd_from_dir \
{Use a folder of this computer as SD card (or hard disk) of the MSX.

Usage:
  sd_from_dir <folder>
  sd_from_dir <folder> ?-card <name>? ?-free <MB>? ?-size <MB>?

Builds a disk image with one Nextor FAT16 partition that holds all the files
and subfolders of <folder>, and inserts it in the card. The image is as big
as the folder needs, plus some free space.

  -card <name>  The card or hard disk to use: hda, hdb, ... The default is
                the first one of the machine. (With a MegaFlashROM SCC+ SD,
                hda and hdb are its two SD card slots.)
  -free <MB>    Free space left on the card (default 16).
  -size <MB>    Size of the card, instead of calculating it.

The image is a copy: what the MSX writes goes to the image, not to the
folder. Use 'sd_to_dir' to copy the files of the card back to a folder.
A file added to the folder later is only seen after 'sd_from_dir' again.

An SD card can be changed while the MSX is running, but the MSX only sees
the new card after a reset. A hard disk can only be changed with the MSX
powered off.
The names of the files must fit in 8.3 characters (other files are skipped
or renamed by 'diskmanipulator import'). The limit is 2000MB.}

proc sd_from_dir {args} {
	variable source_dir
	variable max_mb

	set dir ""
	set card ""
	set free 16
	set size 0
	for {set i 0} {$i < [llength $args]} {incr i} {
		set a [lindex $args $i]
		switch -- $a {
			-card {set card [lindex $args [incr i]]}
			-free {set free [lindex $args [incr i]]}
			-size {set size [lindex $args [incr i]]}
			default {
				if {$dir ne ""} {error "Too many arguments, see 'help sd_from_dir'."}
				set dir $a
			}
		}
	}
	if {$dir eq ""} {error "Missing folder, see 'help sd_from_dir'."}
	set dir [file normalize $dir]
	if {![file isdirectory $dir]} {error "Not a folder: $dir"}
	if {![string is integer -strict $free] || $free < 0} {error "Wrong value for -free: $free"}
	if {![string is integer -strict $size] || $size < 0} {error "Wrong value for -size: $size"}

	if {$card eq ""} {
		set all [cards]
		if {[llength $all] == 0} {
			error "This machine has no SD card or hard disk. Insert an extension that has one first, for example: ext MegaFlashROM_SCC+_SD"
		}
		set card [lindex $all 0]
	} elseif {[info commands $card] eq ""} {
		error "No such card or hard disk: $card"
	}

	lassign [dir_size $dir] bytes count
	set needed [expr {($bytes + 1048575) / 1048576}]
	if {$size == 0} {
		# 3% extra for the FATs and the root directory
		set size [expr {$needed + $needed * 3 / 100 + $free + 2}]
		if {$size < 34} {set size 34} ;# smaller would be FAT12
	} elseif {$size < $needed} {
		error "The folder needs ${needed}MB, more than the given size."
	}
	if {$size > $max_mb} {
		error "The folder needs ${size}MB, more than the limit of ${max_mb}MB."
	}

	set image [file join [image_dir] "[file tail $dir]_$card.dsk"]
	# The image may be the one that's in the card now: take it out first
	# (a card accepts an empty image name only via a new image, so only
	# delete the old file when it's not in use).
	set current ""
	catch {set current [lindex [$card] 1]}
	if {[file normalize $current] eq [file normalize $image]} {
		set image [file join [image_dir] "[file tail $dir]_${card}_[clock seconds].dsk"]
	}
	file delete -- $image
	# 'create' with one size makes an image without partition table. A
	# real SD card has one, so create the file a bit bigger and make the
	# partition table (with one partition) in a second step.
	diskmanipulator create $image -nextor [expr {$size + 1}]M

	# Fill it via the virtual drive, then give it to the card.
	set old_virtual ""
	catch {set old_virtual [lindex [virtual_drive] 1]}
	virtual_drive $image
	diskmanipulator partition virtual_drive -nextor ${size}M
	# 'import' of a folder copies what's in the folder, with its subfolders
	set problems ""
	if {[catch {diskmanipulator import virtual_drive1 $dir} msg]} {
		append problems "\n  $msg"
	} elseif {$msg ne ""} {
		append problems "\n  $msg"
	}
	virtual_drive eject
	if {$old_virtual ne ""} {catch {virtual_drive $old_virtual}}
	fix_partition_type $image

	$card $image
	set source_dir($card) $dir
	# an earlier image of this card, made here, is no longer needed
	if {($current ne "") && ([file normalize $current] ne [file normalize $image]) &&
	    ([file dirname [file normalize $current]] eq [image_dir])} {
		catch {file delete -- $current}
	}

	set result "$card: ${size}MB card with the $count files of $dir (${needed}MB)\nImage: $image"
	if {$problems ne ""} {append result "\nMessages of the import:$problems"}
	append result "\nReset the MSX to make it see the new card. With a MegaFlashROM SCC+ SD the\ncard of the first slot is drive B: (A: is the ROM disk of the cartridge)."
	return $result
}

set_help_text sd_to_dir \
{Copy the files of an SD card (or hard disk) of the MSX to a folder of this
computer.

Usage:
  sd_to_dir                    to the folder of the last 'sd_from_dir'
  sd_to_dir ?-card <name>? ?<folder>?

Files in the folder with the same name are overwritten. Files that were
deleted on the MSX are not deleted from the folder.}

proc sd_to_dir {args} {
	variable source_dir

	set dir ""
	set card ""
	for {set i 0} {$i < [llength $args]} {incr i} {
		set a [lindex $args $i]
		if {$a eq "-card"} {
			set card [lindex $args [incr i]]
		} elseif {$dir eq ""} {
			set dir $a
		} else {
			error "Too many arguments, see 'help sd_to_dir'."
		}
	}
	if {$card eq ""} {
		set all [cards]
		if {[llength $all] == 0} {error "This machine has no SD card or hard disk."}
		set card [lindex $all 0]
		# prefer a card that was made by sd_from_dir
		foreach c $all {
			if {[info exists source_dir($c)]} {set card $c; break}
		}
	} elseif {[info commands $card] eq ""} {
		error "No such card or hard disk: $card"
	}
	if {$dir eq ""} {
		if {![info exists source_dir($card)]} {
			error "Give the folder: $card was not made with 'sd_from_dir'."
		}
		set dir $source_dir($card)
	}
	set dir [file normalize $dir]
	file mkdir $dir
	diskmanipulator chdir ${card}1 /
	diskmanipulator export ${card}1 $dir
	return "Copied the files of $card to $dir"
}

namespace export sd_from_dir sd_to_dir

} ;# namespace sd_from_dir

namespace import sd_from_dir::*
