# Multi-Architecture Linux Kernel Security & Exploit Development with Assembly

**GNU Assembler (GAS)** is the essential choice for multi-architecture Linux kernel security and exploit development because the Linux kernel source tree (`arch/*/`) uses GAS exclusively across x86_64, ARM64, RISC-V, and PowerPC, allowing you to use one toolchain (`binutils`) and inline C assembly across every target.

---

## 1. Why GAS Dominates Multi-Architecture Kernel Exploitation

* **Single Toolchain for All Targets.** On Debian/Ubuntu, you can install cross-assemblers and cross-compilers directly from official repositories (such as `binutils-aarch64-linux-gnu`, `binutils-riscv64-linux-gnu`, and `binutils-powerpc64le-linux-gnu`). NASM and FASM only support x86/x86_64, which makes them unusable for ARM, RISC-V, or PowerPC targets.
* **Direct Kernel Source Parity.** Every architecture-specific file in the Linux kernel (`entry.S`, exception vectors, syscall tables, and `inline asm` barriers) is written in GAS syntax. Reading kernel disassembly in `objdump` or `gdb` matches GAS conventions.
* **C Preprocessor Integration (`.S` files).** Kernel exploits are typically written in C with embedded assembly stubs for syscall invocation, stack pivoting, or register restoration. GAS natively integrates with `gcc -static` cross-compilation workflows.

---

## 2. Architecture-Specific Exploitation Primitives & Assembly Nuances

When porting kernel exploits or writing shellcode/ROP chains across architectures, your assembly focus shifts based on hardware privilege mechanisms and ABI rules:

### x86_64 (Intel / AMD)
* **Privilege & Mitigation Registers.** Exploits revolve around bypassing **SMEP** (Supervisor Mode Execution Prevention), **SMAP** (Supervisor Mode Access Prevention), and **KPTI** (Kernel Page Table Isolation).
* **Key Instructions & Mechanics.**
  * `swapgs` + `iretq` or `sysretq` are required at the end of a shellcode payload to safely transition from Ring 0 back to Ring 3 without triggering a kernel panic.
  * ROP chains frequently target `CR4` bit manipulation or pivot `RSP` onto user-controlled heap/stack buffers.

### ARM64 (AArch64)
* **Privilege & Mitigation Registers.** Instead of x86 rings, ARM64 uses Exception Levels (**EL0** for user space, **EL1** for kernel). Hardware defenses equivalent to SMEP/SMAP are **PXN** (Privileged Execute-Never) and **PAN** (Privileged Access Never), alongside **PAC** (Pointer Authentication Codes) and **MTE** (Memory Tagging Extension) on newer cores.
* **Key Instructions & Mechanics.**
  * Fixed 32-bit instruction width eliminates unaligned instruction gadgets—ROP/JOP chains must align to 4-byte boundaries.
  * Function return addresses are stored in the Link Register (`X30` / `LR`) rather than pushed directly onto the stack by the `bl` instruction, changing how stack overflows hijack control flow.
  * Returning to EL0 requires restoring `SPSR_EL1` and `ELR_EL1` followed by `eret`.

### RISC-V (`riscv64`)
* **Privilege & Mitigation Registers.** Uses **U-mode** (User) and **S-mode** (Supervisor/Kernel). Memory isolation relies on the `sstatus` register—specifically the `SUM` (Supervisor User Memory access) bit, which acts like SMAP, and PMP (Physical Memory Protection).
* **Key Instructions & Mechanics.**
  * Like ARM64, return addresses live in a dedicated register (`ra` / `x1`) via `jal`/`jalr`, and instructions are fixed 32-bit (or 16-bit if the `C` compressed extension is enabled, which increases gadget density).
  * Returning to U-mode requires setting `sepc` and `sstatus` and executing `sret`.

### PowerPC (`ppc64le`)
* **Privilege & Mitigation Registers.** Controlled by the **MSR** (Machine State Register), where `MSR[PR]` determines Problem (user) vs. Privileged (kernel) state.
* **Key Instructions & Mechanics.**
  * Uses the Link Register (`LR`) and Count Register (`CTR`) for indirect branches (`blr`, `bctr`).
  * Function calls heavily rely on the **TOC** (Table of Contents) pointer in `r2`, meaning ROP gadgets must preserve or restore `r2` to avoid crashing when calling kernel helper functions.
  * Returning to user space uses `rfid` (Return from Interrupt Doubleword).

---

## 3. Setting Up a Multi-Architecture Exploit Lab on Debian/Ubuntu

You can assemble, compile, and debug exploits for all four architectures on a single x86_64 Debian/Ubuntu host using cross-toolchains and QEMU system emulation:

```bash
# Install cross-assemblers (GAS), cross-compilers, and multi-arch GDB
sudo apt update
sudo apt install -y \
  gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  gcc-riscv64-linux-gnu binutils-riscv64-linux-gnu \
  gcc-powerpc64le-linux-gnu binutils-powerpc64le-linux-gnu \
  gdb-multiarch qemu-system-x86 qemu-system-arm qemu-system-misc qemu-system-ppc
```

### Compiling a Static Exploit Binary per Architecture
Kernel exploit payloads executed inside minimal QEMU `initramfs` environments should always be statically linked so they do not depend on target shared libraries:

* **x86_64:** `gcc -static -O2 exploit.c -o exploit_x86_64`
* **ARM64:** `aarch64-linux-gnu-gcc -static -O2 exploit.c -o exploit_arm64`
* **RISC-V:** `riscv64-linux-gnu-gcc -static -O2 exploit.c -o exploit_riscv64`
* **PowerPC64LE:** `powerpc64le-linux-gnu-gcc -static -O2 exploit.c -o exploit_ppc64le`

---

## Summary Comparison Across Kernel Exploitation Targets

| Feature / Mechanism | x86_64 (Intel/AMD) | ARM64 (AArch64) | RISC-V (`riscv64`) | PowerPC (`ppc64le`) |
| :--- | :--- | :--- | :--- | :--- |
| **Primary Assembler** | GAS (`as`) or NASM | GAS (`aarch64-linux-gnu-as`) | GAS (`riscv64-linux-gnu-as`) | GAS (`powerpc64le-linux-gnu-as`) |
| **Instruction Width** | Variable (1–15 bytes) | Fixed 32-bit (4 bytes) | 32-bit (16-bit w/ `C` ext.) | Fixed 32-bit (4 bytes) |
| **Return Address Storage** | Stack (`RSP`) | Link Register (`X30` / `LR`) | Link Register (`ra` / `x1`) | Link Register (`LR`) |
| **User-Access Prevention** | SMAP (`CR4.SMAP`) | PAN (`PSTATE.PAN`) | `sstatus.SUM` | `MSR` / Radix/Hash MMU keys |
| **User-Exec Prevention** | SMEP (`CR4.SMEP`) | PXN (Page Table bit) | Page Table `U`-bit enforcement | Page Table `No-Execute` bit |
| **Kernel -> User Return** | `swapgs` + `iretq`/`sysretq` | `eret` (`ELR_EL1` / `SPSR_EL1`) | `sret` (`sepc` / `sstatus`) | `rfid` (`SRR0` / `SRR1`) |
