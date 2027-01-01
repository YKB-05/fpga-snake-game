param([string]$ToolDir='C:/Xilinx/2025.2/gnu/riscv/nt/bin')
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
    $tmp=New-Item -ItemType Directory -Force -Path ../build
    & "$ToolDir/riscv64-unknown-elf-gcc.exe" -march=rv32im_zicsr -mabi=ilp32 -Os -ffreestanding -nostdlib -mno-relax -msmall-data-limit=0 '-Wl,--build-id=none' -T memory.ld snake.S -o "$tmp/fw.elf"
    if ($LASTEXITCODE) {throw 'firmware link failed'}
    foreach ($pair in @('imem:.text','dmem:.data')) {
        $name,$section=$pair.Split(':')
        & "$ToolDir/riscv64-unknown-elf-objcopy.exe" -O binary -j $section "$tmp/fw.elf" "$tmp/$name.bin"
        if ($LASTEXITCODE) {throw 'objcopy failed'}
        $bytes=[IO.File]::ReadAllBytes("$tmp/$name.bin")
        if ($bytes.Length -gt 65536) {throw 'memory overflow'}
        [Array]::Resize([ref]$bytes,65536)
        $lines=for ($i=0;$i -lt 65536;$i+=4) {[BitConverter]::ToUInt32($bytes,$i).ToString('x8')}
        $dest=Join-Path $PSScriptRoot "$name.mem"
        [IO.File]::WriteAllLines($dest,[string[]]$lines)
    }
} finally {Pop-Location}

