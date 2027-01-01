ENTRY(_start)
SECTIONS { /DISCARD/ : { *(.note*) }
 . = 0x80000000;
 .text : { *(.text.start) *(.text*) }
 . = 0x20000000;
 .data : { KEEP(*(.sim_scale)) *(.rodata*) *(.data*) *(.sdata*) }
 ASSERT(_start == 0x80000000,"Reset vector mismatch")
 .bss : { *(.sbss*) *(.bss*) *(COMMON) }
 ASSERT(. < 0x2000f000,"DMEM stack overlap")
}

