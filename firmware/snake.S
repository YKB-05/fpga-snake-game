# RV32IM. Coordinates = 16*y+x. Body ring holds byte coordinates.
.section .sim_scale,"aw"
scale: .word 1
.section .bss
.balign 4
board: .space 64
ring:  .space 256
.section .text.start,"ax"
.global _start
_start:
    li s0,0x40002000
    li s1,0x40003000
    la s2,board
    la s3,ring
    li s4,0                # ACK and display toggles
    li t0,-1
    sw t0,20(s0)
boot:
    li t5,2
    call tone
    li t5,3
    call tone
main_menu:
    li s5,5
    li s6,0
    call splash
select_game:
    lw t0,0(s0)
    andi t0,t0,7
    beqz t0,select_game
    li t1,0x20000000
    xor s4,s4,t1
    sw t1,16(s0)
    li t1,1
    li t2,5
    beq t0,t2,menu_hold
    bne t0,t1,select_game

    # Play the existing boot chime over the opening wipe.
    li t5,2
    call tone
    li t5,3
    call tone
    li s5,6
    li s6,1
open_frame:
    call splash
    addi s6,s6,1
    li t0,9
    blt s6,t0,open_frame
restart:
    li s5,1
    call play_music
    j init
play_music:
    mv a4,ra
    li t5,2
    call tone
    li t5,1
    call tone
    jr a4
# Header carries the phase. Each bee row has two 8-pixel halves.
splash:
    li t6,0x10000000
    xor s4,s4,t6
    li t0,0x08000000
    or t0,t0,s4
    slli t1,s5,24
    or t0,t0,t1
    or t0,t0,s6
    sw t0,4(s0)
    la t1,bee
    li t0,0
    li t2,0x200000
splash_row:
    lhu t3,0(t1)
    or t3,t3,t0
    xor s4,s4,t6
    or t3,t3,s4
    sw t3,4(s0)
    addi t1,t1,2
    li t4,65536
    add t0,t0,t4
    bne t0,t2,splash_row
    ret
return_menu:
    # Reverse the boot chime as the menu reappears.
    li t5,2
    call tone
    li t5,2
    call tone
    # Reveal the menu in reverse order.
    li s5,6
    li s6,8
reveal:
    call splash
    addi s6,s6,-1
    bnez s6,reveal
    j main_menu
shutdown:
    sw zero,0(s1)
    li t5,2
    call tone
    li t5,2
    call tone
    li s5,7
    li s6,1
fly:
    call splash
    addi s6,s6,1
    li t0,19
    blt s6,t0,fly
    li s6,0
    call splash
off:
    j off
menu_hold:
    call held_five
    beqz a0,select_game
    j shutdown
held_five:
    sw zero,0(s1)
    sw zero,8(s1)
    sw zero,12(s1)
    li t0,1
    sw t0,0(s1)
    la t0,scale
    lw t0,0(t0)
    li t1,1
    li t2,100000000
    beq t0,t1,hold
    li t2,16000
hold:
    lw t0,0(s0)
    andi a0,t0,8
    beqz a0,hold_end
    lw t0,8(s1)
    bltu t0,t2,hold
hold_end:
    sw zero,0(s1)
    ret
init:
    li t0,60
clear:
    add t1,s2,t0
    sw zero,0(t1)
    addi t0,t0,-4
    bgez t0,clear
    li gp,0                # Bonus cell
    li tp,0                # Remaining moves
    li a6,0                # Growth debt
    li a7,0                # Normal meals since last bonus
    li s6,0                # tail index
    li s7,3                # length
    li s8,0x87             # head
    li s9,0x8a             # first food
    li s10,4               # facing
    li s11,0               # queued direction
    li t0,0x00878685
    sw t0,0(s3)
    li t0,0xe0
    sw t0,32(s2)
    j rearm
poll:
    lw t0,0(s0)
    andi t0,t0,7
    beqz t0,clock
    # Keep a second turn in the hardware FIFO until the next step.
    li t1,5
    bgeu t0,t1,ack
    li t1,1
    bne s5,t1,ack
    bnez s11,clock
ack:
    li t1,0x20000000
    xor s4,s4,t1
    # XOR only ACK. Preserve the display payload.
    sw t1,16(s0)
    li t1,6
    beq t0,t1,restart
    li t1,5
    beq t0,t1,menu
    li t1,1
    bgtu s5,t1,poll
    # 1/2 vertical, 3/4 horizontal. Disallow reversal.
    addi t2,t0,-1
    addi t3,s10,-1
    xor t2,t2,t3
    li t3,1
    beq t2,t3,clock
    mv s11,t0
    bnez s5,clock
    li s5,1
    j rearm
menu:
    li t1,2
    beq s5,t1,paused_press

    li t1,1
    bne s5,t1,check_exit
    j pause
check_exit:
    call held_five
    bnez a0,return_menu
    j poll
paused_press:
    call held_five
    bnez a0,return_menu
resume:
    call play_music
    li s5,1
    j rearm
pause:
    li t5,3
    call tone
    li t5,2
    call tone
    li s5,2
    li s11,0
    sw zero,0(s1)
    call draw
    j check_exit
rearm:
    sw zero,0(s1)
    call set_period
    sw zero,20(s1)
    sw zero,8(s1)
    sw zero,12(s1)
    li t0,1
    sw t0,40(s1)
    call draw
    li t0,1
    bne s5,t0,poll
    li t0,3
    sw t0,0(s1)
    j poll
clock:
    li t1,1
    bne s5,t1,poll
    lw t0,40(s1)
    andi t0,t0,1
    beqz t0,poll
    sw t0,40(s1)
    beqz s11,advance
    mv s10,s11
    li s11,0
advance:
    li t6,0                # Score changed this step?
    andi t0,s8,15
    li t1,1
    beq s10,t1,up
    li t1,2
    beq s10,t1,down
    li t1,3
    beq s10,t1,left
    li t1,15
    beq t0,t1,lose
    addi a0,s8,1
    j check
left:
    beqz t0,lose
    addi a0,s8,-1
    j check
up:
    addi a0,s8,-16
    j check
down:
    addi a0,s8,16
check:
    li t0,255
    bgtu a0,t0,lose
    add t1,s3,s6
    lbu a1,0(t1)
    bnez a6,solid
    beq a0,a1,remove
solid:
    call occupied
    bnez a4,lose
    beq a0,s9,grow
    beqz tp,no_bonus
    bne a0,gp,age_bonus
    # 12..9 moves give 3, 8..5 give 2, 4..1 give 1.
    addi t0,tp,3
    srli t0,t0,2
    add a6,a6,t0
    li tp,0
    li t5,3
    call tone
    li t6,1
    li t5,1
    call tone
    j consume
age_bonus:
    addi tp,tp,-1
no_bonus:
    bnez a6,consume
remove:
    mv a5,a0
    mv a0,a1
    call occupied
    xor a3,a3,a2
    sw a3,0(t2)
    mv a0,a5
    addi s6,s6,1
    andi s6,s6,255
    j insert
grow:
    addi a7,a7,1
    beqz tp,meal
    addi tp,tp,-1
meal:
    li t6,1
    li t5,1
    call tone
    j expand
consume:
    addi a6,a6,-1
expand:
    addi s7,s7,1
insert:
    mv s8,a0
    call occupied
    or a3,a3,a2
    sw a3,0(t2)
    add t0,s6,s7
    addi t0,t0,-1
    andi t0,t0,255
    add t0,s3,t0
    sb s8,0(t0)
    li t0,256
    beq s7,t0,win
    bne s8,s9,show
    # Reserve the last free cell for regular food.
    li t0,255
    bne s7,t0,food
    li tp,0
    # Full-period LCG modulo 256. Stop on a free cell.
food:
    li t0,29
    mul a0,s9,t0
    addi a0,a0,37
    andi a0,a0,255
    mv s9,a0
    call occupied
    bnez a4,food
    beqz tp,spawn_check
    beq s9,gp,food
spawn_check:
    li t0,3
    bne a7,t0,show
    li a7,0
    # Try straight, clockwise and counterclockwise at distance 3.
    li t1,1
    beq s10,t1,bonus_up
    li t1,2
    beq s10,t1,bonus_down
    li t1,3
    beq s10,t1,bonus_left
    li t1,0x00f01001
    j candidates
bonus_left:
    li t1,0x00f010ff
    j candidates
bonus_up:
    li t1,0x0001fff0
    j candidates
bonus_down:
    li t1,0x0001ff10
candidates:
    # Try three straight steps. Check the entire path.
    li t0,3
try_dir:
    slli t4,t1,24
    srai t4,t4,24
    srli t1,t1,8
    mv a0,s8
    li a5,3
try_step:
    add a0,a0,t4
    li t2,255
    bgtu a0,t2,next_dir
    xor t2,a0,s8
    li t3,1
    beq t4,t3,horizontal
    li t3,-1
    bne t4,t3,test_cell
horizontal:
    andi t2,t2,240
    bnez t2,next_dir
test_cell:
    beq a0,s9,next_dir
    call occupied
    bnez a4,next_dir
    addi a5,a5,-1
    bnez a5,try_step
    mv gp,a0
    li tp,12
    j show
next_dir:
    addi t0,t0,-1
    bnez t0,try_dir
show:
    # Keep auto-reload running across meals.
    beqz t6,render
    call set_period
render:
    call draw
    j poll
lose:
    li t5,3
    call tone
    li t5,3
    call tone
    li s5,3
    j rearm
win:
    li t5,3
    call tone
    li t5,2
    call tone
    li s5,4
    j rearm
# Pulse GPIO[31:30] using SET and CLEAR. Preserve display and ACK.
tone:
    slli t5,t5,30
    sw t5,8(s0)
    sw t5,12(s0)
    ret
occupied:
    srli t2,a0,4
    slli t2,t2,2
    add t2,s2,t2
    lw a3,0(t2)
    andi t3,a0,15
    li a2,1
    sll a2,a2,t3
    and a4,a3,a2
    ret
set_period:
    mv a5,ra
    call get_score
    slli t1,t1,2
    la t0,periods
    add t0,t0,t1
    lw t1,0(t0)
    la t0,scale
    lw t0,0(t0)
    divu t1,t1,t0
    sw t1,16(s1)
    jr a5
get_score:
    addi t1,s7,-3
    add t1,t1,a6
    li t2,253
    bleu t1,t2,score_ok
    mv t1,t2
score_ok:
    ret
draw:
    mv a5,ra
    li t6,0x10000000
    xor s4,s4,t6
    li t0,0x08000000
    or t0,t0,s4
    slli t1,s5,24
    or t0,t0,t1
    call get_score
    slli t1,t1,16
    or t0,t0,t1
    slli t1,s8,8
    or t0,t0,t1
    or t0,t0,s9
    sw t0,4(s0)
    li t0,0
    mv t1,s2
    li t2,0x100000
    li t3,0x10000
row:
    lw t4,0(t1)
    xor s4,s4,t6
    or t4,t4,s4
    or t4,t4,t0
    beqz tp,send_row
    srli a0,gp,4
    srli a1,t0,16
    bne a0,a1,send_row
    li a0,0x04000000
    or t4,t4,a0
    andi a0,gp,15
    slli a0,a0,22
    or t4,t4,a0
    addi a0,tp,3
    srli a0,a0,2
    slli a0,a0,20
    or t4,t4,a0
send_row:
    sw t4,4(s0)
    addi t1,t1,4
    add t0,t0,t3
    bne t0,t2,row
    jr a5

.section .rodata
.balign 4
# floor(4000000 / (1 + log2(1 + score / 5) / 4)), scores 0..253.
periods:
    .word 4000000,3753195,3567107,3420212,3300332,3200000,3114353,3040071
    .word 2974800,2916819,2864835,2817857,2775111,2735979,2699966,2666666
    .word 2635745,2606923,2579965,2554672,2530873,2508422,2487191,2467069
    .word 2447960,2429778,2412447,2395901,2380078,2364927,2350398,2336449
    .word 2323040,2310135,2297703,2285714,2274140,2262958,2252145,2241680
    .word 2231543,2221718,2212187,2202936,2193950,2185216,2176723,2168459
    .word 2160412,2152574,2144935,2137486,2130219,2123127,2116201,2109436
    .word 2102825,2096362,2090041,2083856,2077803,2071877,2066072,2060386
    .word 2054813,2049349,2043992,2038736,2033580,2028519,2023551,2018672
    .word 2013881,2009173,2004547,2000000,1995529,1991133,1986809,1982556
    .word 1978370,1974251,1970196,1966204,1962273,1958402,1954588,1950830
    .word 1947127,1943478,1939881,1936334,1932837,1929388,1925987,1922631
    .word 1919320,1916053,1912829,1909647,1906505,1903404,1900341,1897317
    .word 1894330,1891380,1888465,1885585,1882740,1879928,1877149,1874402
    .word 1871687,1869002,1866348,1863723,1861128,1858561,1856022,1853510
    .word 1851025,1848567,1846134,1843727,1841345,1838987,1836653,1834343
    .word 1832056,1829792,1827550,1825330,1823132,1820955,1818799,1816663
    .word 1814547,1812452,1810375,1808318,1806280,1804261,1802259,1800276
    .word 1798310,1796362,1794430,1792516,1790618,1788737,1786871,1785022
    .word 1783188,1781369,1779566,1777777,1776003,1774244,1772499,1770768
    .word 1769051,1767348,1765658,1763981,1762318,1760667,1759029,1757404
    .word 1755791,1754190,1752602,1751025,1749460,1747906,1746365,1744834
    .word 1743314,1741806,1740308,1738821,1737345,1735879,1734423,1732978
    .word 1731542,1730117,1728701,1727295,1725899,1724512,1723134,1721766
    .word 1720407,1719056,1717715,1716383,1715059,1713744,1712437,1711138
    .word 1709848,1708567,1707293,1706027,1704769,1703519,1702277,1701043
    .word 1699816,1698596,1697384,1696180,1694982,1693792,1692609,1691433
    .word 1690264,1689102,1687946,1686798,1685656,1684520,1683391,1682269
    .word 1681153,1680043,1678940,1677843,1676751,1675666,1674588,1673515
    .word 1672447,1671386,1670331,1669281,1668237,1667198,1666166,1665138
    .word 1664116,1663100,1662089,1661083,1660082,1659087,1658097,1657112
    .word 1656132,1655157,1654186,1653221,1652261,1651306

.balign 4
bee:
    .word 0x00000000
    .word 0x30300000
    .word 0x0cc3cf00
    .word 0x0fcebac0
    .word 0x303ebac0
    .word 0xd55fff00
    .word 0xf75d75f0
    .word 0xd75d75dc
    .word 0xd55d75df
    .word 0x3f5d75dc
    .word 0x0d5d75f0
    .word 0x03ffffc0
    .word 0x0030c300
    .word 0x003cf3c0
    .word 0x00000000
    .word 0x00000000

