# the Run/Debug Configurations dialog (JetBrains IDEs' window of that name): a modal card over the
# window that edits PROJECT/.rhun/launch.ini. At the left, the configurations grouped by debugger
# (launch, test and attach marked by their icons), with Add (an installed debugger's template), Remove,
# Copy, Move Up and Move Down; at the right, the selected one: Name, the debugger, Launch or Attach, its
# mode (when the debugger declares modes), what it runs or attaches to, the arguments, working
# directory and environment, then the options added from Modify options (keys the debugger declares,
# Paths to .env files, Before launch, After the session), each with a x. Keys the form does not know
# stay in the section as they are; comments and the text before the first section stay too. OK and
# Apply save the file, Run and Debug save it and start the configuration, Cancel and Escape drop the
# changes.
#
#   cdlg_open(add)                      the dialog (Edit Configurations); add 1 also opens the templates
#   cdlg_is_open() -> eax               a modal layer (app_modal_open)
#   cdlg_draw()                         among the overlays, under menus and the palette
#   cdlg_key(keysym, cp, mods) -> eax   1: the dialog took the key (every key while it is open)
#   cdlg_field() -> rax                 the field with the keys, or 0 (focused_field)
#   cdlg_add_template(ptr, len)         a template's section chosen while the dialog is open
#   cdlg_dump(sb)                       print-cfg-dialog
.include "rhun.inc"

.equ CD_MAX, 96                 # configurations
.equ CD_F_MAX, 20               # fields
.equ CD_KEY_MAX, 64
.equ CD_MENU_MAX, 48
.equ CDR_SIZE, SB_SIZE * 2      # a configuration: its name, then its section's lines after the header
.equ ID_CD, 0x5f1000            # + part: buttons (cd_part ids)
.equ ID_CD_FIELD, 0x5f0140      # + field
.equ ID_CD_X, 0x5f0160          # + field: its x

# the parts as last drawn (for tests and clicks): indexes into cd_rects
.equ CP_TREE, 0
.equ CP_ADD, 1
.equ CP_REMOVE, 2
.equ CP_COPY, 3
.equ CP_UP, 4
.equ CP_DOWN, 5
.equ CP_DEBUGGER, 6
.equ CP_LAUNCH, 7
.equ CP_ATTACH, 8
.equ CP_MODE, 9
.equ CP_MODIFY, 10
.equ CP_OK, 11
.equ CP_APPLY, 12
.equ CP_CANCEL, 13
.equ CP_RUN, 14
.equ CP_RUNMORE, 15
.equ CP_OPEN, 16
.equ CP_CLOSE, 17
.equ CP_SORT, 18
.equ CP_NEWTASK, 19
.equ CP_FIELD, 20               # + field
.equ CP_FX, 44                  # + field: its x
.equ CD_STEPS_MAX, 16
.equ CP_KIND, 64                # + 0 shell, 1 node, 2 python (a task's kind)
.equ CP_STEPADD, 67             # + 0 Before launch, 1 After session: its Add task
.equ CP_STEP, 69                # + list * CD_STEPS_MAX * 4 + step * 4 + 0 name, 1 up, 2 down, 3 x
.equ CD_VARS_MAX, 32           # a variables table's rows
.equ CP_ACTIVE, CP_STEP + 2 * CD_STEPS_MAX * 4  # an environment's Set as active
.equ CP_BFAILS, CP_ACTIVE + 1   # + 0 ask, 1 stop, 2 launch (If one fails, beside Before launch's Add task)
.equ CP_VARADD, CP_BFAILS + 3   # a variables table's Add variable
.equ CP_VAR, CP_VARADD + 1      # + row * 3 + 0 name, 1 value, 2 x
.equ CP_MAX, CP_VAR + 3 * CD_VARS_MAX
.equ ID_CD_VAR, 0x5f1400        # + cell: a variables table's fields
.equ CF_VAR, 1000               # cd_focus: + cell (row * 2 + 0 name, 1 value)

# field kinds
.equ CK_NAME, 0
.equ CK_TEXT, 1
.equ CK_BOOL, 2
.equ CK_ENV, 3
.equ CK_STEPS, 4                # before or after: a list of tasks (A | B)
.equ CK_VARS, 5                 # a Name / Value table: env.NAME lines, or an environment's variables

.bss
.p2align 3
.globl cd_open
cd_open: .long 0
cd_focus: .long 0               # 0 the list, k a field (k = its index + 1)
cd_sel: .long 0                 # the selected configuration, -1 none
cd_n: .long 0
cd_dirty: .long 0               # changes not saved
cd_mkind: .long 0               # the open menu: 1 debugger, 2 mode, 3 modify options, 4 run or debug
cd_nf: .long 0
cd_attach: .long 0              # the selected one attaches (request = attach)
cd_err: .long 0                 # the file could not be written (shown in the footer)
.p2align 3
cd_recs: .zero CDR_SIZE * CD_MAX
cd_pre: .zero SB_SIZE           # launch.ini before its first section
cd_tree: .quad 0
cd_tmp: .zero SB_SIZE
cd_tmp2: .zero SB_SIZE
cd_keyb: .zero SB_SIZE          # env_apply: the key being set
cd_sval: .zero SB_SIZE          # a step list's value, parsed into cd_stp
cd_snew: .zero SB_SIZE          # and as it is written back
cd_swapb: .zero CDR_SIZE        # cd_swap and cd_remove: a record's headers in passing
cd_out: .zero SB_SIZE           # the file being written
cd_path: .zero SB_SIZE          # PROJECT/.rhun/launch.ini
cd_types: .zero SB_SIZE         # the tree's groups: each type, LF after it
cd_title: .zero SB_SIZE         # the debugger's title (a button's label)
cd_tf: .zero TF_SIZE * CD_F_MAX
cd_fkey: .zero CD_KEY_MAX * CD_F_MAX    # each field's key (NUL-terminated)
cd_fkind: .zero 4 * CD_F_MAX
cd_fopt: .zero 4 * CD_F_MAX     # 1: an option (it has an x)
cd_flab: .zero 8 * CD_F_MAX     # its label (cstr), 0: its key
cd_fph: .zero 8 * CD_F_MAX      # its placeholder (cstr), 0: none
cd_fhint: .zero 8 * CD_F_MAX    # a line of help under it (cstr), 0: none
cd_rects: .zero 16 * CP_MAX
cd_mtext: .zero SB_SIZE         # the menu's labels and values: "label\0value\0" per item
cd_mitems: .zero 16 * (CD_MENU_MAX + 1)
cd_mvals: .zero 8 * CD_MENU_MAX # each item's value (cstr) in cd_mtext
cd_mn: .long 0
cd_ntpl: .long 0
cd_wantadd: .long 0             # + to open after the next draw
cd_nvars: .long 0               # the variables table's rows
cd_vfield: .long 0              # its field, -1 none (cd_layout sets it)
cd_vmode: .long 0               # 0 a configuration's env.NAME lines, 1 an environment's variables
.p2align 3
cd_vtf: .zero TF_SIZE * 2 * CD_VARS_MAX
cd_vswap: .zero TF_SIZE                # the + menu: its first items are templates, then Task, Input
cd_rowextra: .long 0
cd_fscroll: .long 0             # the form scrolled down by
cd_fheight: .long 0             # all it holds, as last drawn
cd_lastfocus: .long 0           # the focus the form last brought into view            # cd_row: pixels its field takes past one row (a step list)
cd_mfield: .long 0              # the step list a menu adds to (its field)
cd_stp: .zero 16 * CD_STEPS_MAX # a step list's names: ptr, len (into cd_sval)
cd_nst: .long 0
.p2align 3
cd_stdx: .quad 0                # more keys the form shows on its own (a task's, an input's), 0 none
.p2align 3
cd_nextph: .quad 0              # the placeholder the next cd_field takes (then 0 again)
cd_nexthint: .quad 0            # and its help line

.text

# ---------------- the configurations ----------------

# cd_rec(i) -> rax the i-th configuration (its name SB; its lines SB at + SB_SIZE)
cd_rec:
    imul rax, rdi, CDR_SIZE
    lea rcx, [rip + cd_recs]
    add rax, rcx
    ret

# cd_sbset(sb, ptr, len): sb holds exactly these bytes
cd_sbset:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    call sb_clear
    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    call sb_push
    pop r13
    pop r12
    pop rbx
    ret

# cd_z(sb) -> rax its bytes with a NUL after them (not counted)
cd_z:
    push rbx
    mov rbx, rdi
    xor esi, esi
    call sb_push_byte
    dec qword ptr [rbx + SB_len]
    mov rax, [rbx + SB_ptr]
    pop rbx
    ret

# cd_lini(): cd_path = PROJECT/.rhun/launch.ini -> eax 0 without a project
cd_lini:
    PROLOGUE
    xor eax, eax
    mov rsi, [rip + g_project]
    test rsi, rsi
    jz 9f
    lea rdi, [rip + cd_path]
    call sb_clear
    lea rdi, [rip + cd_path]
    mov rsi, [rip + g_project]
    call sb_push_cstr
    lea rdi, [rip + cd_path]
    lea rsi, [rip + .Lf_launch]
    call sb_push_cstr
    lea rdi, [rip + cd_path]
    call cd_z
    mov eax, 1
9:  EPILOGUE

# cd_load(): the file's sections into cd_recs (the text before the first one into cd_pre)
cd_load:
    PROLOGUE 16
    mov dword ptr [rip + cd_n], 0
    lea rdi, [rip + cd_pre]
    call sb_clear
    call cd_lini
    test eax, eax
    jz 9f
    mov rdi, [rip + cd_path + SB_ptr]
    mov esi, 1048576
    call vfs_read_limited
    test rax, rax
    jz 9f
    mov [rsp], rax
    mov r12, rax                # the line
    lea r13, [rax + rdx]        # the end
    mov r14, -1                 # the configuration its lines go to, -1 the text before
1:  cmp r12, r13
    jae 8f
    mov r15, r12
2:  cmp r15, r13
    jae 3f
    cmp byte ptr [r15], 10
    je 3f
    inc r15
    jmp 2b
3:  # [r12, r15) is a line; a header "[name]" starts a configuration
    mov rbx, r12
31: cmp rbx, r15
    jae 5f
    cmp byte ptr [rbx], ' '
    jne 32f
    inc rbx
    jmp 31b
32: cmp byte ptr [rbx], '['
    jne 5f
    lea rcx, [rbx + 1]
    mov rdx, rcx
33: cmp rdx, r15
    jae 5f
    cmp byte ptr [rdx], ']'
    je 34f
    inc rdx
    jmp 33b
34: mov eax, [rip + cd_n]
    cmp eax, CD_MAX
    jae 5f
    inc dword ptr [rip + cd_n]
    mov r14, rax
    mov [rsp + 8], rcx
    sub rdx, rcx
    push rdx
    push rdx
    mov rdi, r14
    call cd_rec
    mov rbx, rax
    mov rdi, rbx
    call sb_clear
    lea rdi, [rbx + SB_SIZE]
    call sb_clear
    pop rdx
    pop rdx
    mov rdi, rbx
    mov rsi, [rsp + 8]
    call sb_push
    jmp 7f
5:  lea rdi, [rip + cd_pre]     # the line, with its newline, where it belongs
    test r14, r14
    js 51f
    mov rdi, r14
    call cd_rec
    lea rdi, [rax + SB_SIZE]
51: mov rsi, r12
    mov rdx, r15
    sub rdx, r12
    push rdi
    push rdi
    call sb_push
    pop rdi
    pop rdi
    mov esi, 10
    call sb_push_byte
7:  lea r12, [r15 + 1]
    jmp 1b
8:  mov rdi, [rsp]
    call mem_free
    # the configurations' trailing blank lines go (the file is written with one between them)
    xor ebx, ebx
81: cmp ebx, [rip + cd_n]
    jae 9f
    mov edi, ebx
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    call cd_trim
    inc ebx
    jmp 81b
9:  mov dword ptr [rip + cd_dirty], 0
    EPILOGUE

# cd_trim(sb): its trailing blank lines go (each kept line ends with LF)
cd_trim:
    mov rax, [rdi + SB_len]
    mov rcx, [rdi + SB_ptr]
1:  test rax, rax
    jz 2f
    movzx edx, byte ptr [rcx + rax - 1]
    cmp edx, 10
    je 11f
    cmp edx, ' '
    je 11f
    cmp edx, 13
    jne 2f
11: dec rax
    jmp 1b
2:  test rax, rax
    jz 3f
    mov byte ptr [rcx + rax], 10
    inc rax
3:  mov [rdi + SB_len], rax
    ret

# cd_save() -> eax 1 when launch.ini was written: the text before, then each section, a blank line
#   between them
cd_save:
    PROLOGUE
    call cd_lini
    test eax, eax
    jz 9f
    lea rdi, [rip + cd_out]     # the text before the first section, as it was
    call sb_clear
    lea rdi, [rip + cd_out]
    mov rsi, [rip + cd_pre + SB_ptr]
    mov rdx, [rip + cd_pre + SB_len]
    call sb_push
    xor ebx, ebx
1:  cmp ebx, [rip + cd_n]
    jae 5f
    mov edi, ebx
    call cd_rec
    mov r12, rax
    test ebx, ebx               # a blank line between sections
    jz 2f
    lea rdi, [rip + cd_out]
    mov esi, 10
    call sb_push_byte
2:  lea rdi, [rip + cd_out]
    mov esi, '['
    call sb_push_byte
    lea rdi, [rip + cd_out]
    mov rsi, [r12 + SB_ptr]
    mov rdx, [r12 + SB_len]
    call sb_push
    lea rdi, [rip + cd_out]
    mov esi, ']'
    call sb_push_byte
    lea rdi, [rip + cd_out]
    mov esi, 10
    call sb_push_byte
    lea rdi, [r12 + SB_SIZE]
    call cd_trim
    lea rdi, [rip + cd_out]
    mov rsi, [r12 + SB_SIZE + SB_ptr]
    mov rdx, [r12 + SB_SIZE + SB_len]
    call sb_push
    inc ebx
    jmp 1b
5:  mov rdi, [rip + cd_path + SB_ptr]
    call vfs_mkdir_parent
    mov rdi, [rip + cd_path + SB_ptr]
    mov rsi, [rip + cd_out + SB_ptr]
    mov rdx, [rip + cd_out + SB_len]
    call vfs_write_all
    xor ecx, ecx
    test rax, rax
    setne cl
    mov [rip + cd_err], ecx
    xor eax, eax
    test ecx, ecx
    jnz 9f
    mov dword ptr [rip + cd_dirty], 0
    mov eax, 1
9:  EPILOGUE

# ---------------- a section's keys ----------------

# kv_line(ptr, end) -> rax the key's start, rdx its length, rcx the value's start (after "= " ),
#   r8 the value's length (trimmed); rax 0 for a line that is not "key = value"
kv_line:
    mov r9, rdi
1:  cmp r9, rsi
    jae 8f
    cmp byte ptr [r9], ' '
    jne 2f
    inc r9
    jmp 1b
2:  movzx eax, byte ptr [r9]
    cmp eax, '#'
    je 8f
    cmp eax, ';'
    je 8f
    cmp eax, '='
    je 8f
    mov r10, r9                 # the key's end
3:  cmp r10, rsi
    jae 8f
    movzx eax, byte ptr [r10]
    cmp eax, '='
    je 4f
    inc r10
    jmp 3b
4:  lea rcx, [r10 + 1]          # the value
    mov r11, r10
41: cmp r11, r9                 # the key without trailing spaces
    jbe 42f
    cmp byte ptr [r11 - 1], ' '
    jne 42f
    dec r11
    jmp 41b
42: cmp rcx, rsi
    jae 44f
    cmp byte ptr [rcx], ' '
    jne 44f
    inc rcx
    jmp 42b
44: mov r8, rsi                 # the value without trailing spaces or CR
45: cmp r8, rcx
    jbe 46f
    movzx eax, byte ptr [r8 - 1]
    cmp eax, ' '
    je 451f
    cmp eax, 13
    jne 46f
451: dec r8
    jmp 45b
46: sub r8, rcx
    mov rax, r9
    mov rdx, r11
    sub rdx, r9
    ret
8:  xor eax, eax
    ret

# kv_find(lines SB, key ptr, len) -> rax the line's start offset, rdx its end offset (after LF),
#   rcx the value's ptr, r8 its length; rax -1 when the key is not there
kv_find:
    PROLOGUE
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    xor r14d, r14d              # offset
1:  cmp r14, [rbx + SB_len]
    jae 8f
    mov r15, r14
2:  cmp r15, [rbx + SB_len]
    jae 3f
    mov rax, [rbx + SB_ptr]
    cmp byte ptr [rax + r15], 10
    je 3f
    inc r15
    jmp 2b
3:  mov rdi, [rbx + SB_ptr]
    lea rsi, [rdi + r15]
    add rdi, r14
    call kv_line
    test rax, rax
    jz 5f
    push rcx
    push r8
    mov rdi, rax
    mov rsi, rdx
    mov rdx, r12
    mov rcx, r13
    call str_eq
    pop r8
    pop rcx
    test eax, eax
    jz 5f
    mov rax, r14
    lea rdx, [r15 + 1]
    cmp rdx, [rbx + SB_len]
    jbe 9f
    mov rdx, [rbx + SB_len]
    jmp 9f
5:  lea r14, [r15 + 1]
    jmp 1b
8:  mov rax, -1
9:  EPILOGUE

# kv_get(lines SB, key cstr) -> rax the value's ptr, rdx its length; rax 0 when not there
kv_get:
    PROLOGUE
    mov rbx, rdi
    mov r12, rsi
    mov rdi, rsi
    call strlen
    mov rdi, rbx
    mov rsi, r12
    mov rdx, rax
    call kv_find
    cmp rax, -1
    je 8f
    mov rax, rcx
    mov rdx, r8
    EPILOGUE
8:  xor eax, eax
    xor edx, edx
    EPILOGUE

# kv_is(lines SB, key cstr, word cstr) -> eax 1 when the key's value is that word
kv_is:
    PROLOGUE
    mov r12, rdx
    call kv_get
    test rax, rax
    jz 8f
    mov rdi, rax
    mov rsi, rdx
    mov rdx, r12
    call str_eq_cstr
    EPILOGUE
8:  xor eax, eax
    EPILOGUE

# kv_set(lines SB, key cstr, value ptr, len, keep empty): the key's line says this value, added at
#   the end when it was not there; an empty value takes the line away unless keep empty is 1
kv_set:
    PROLOGUE 16
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    mov [rsp], r8d
    lea rdi, [rip + cd_tmp2]    # the new line
    call sb_clear
    lea rdi, [rip + cd_tmp2]
    mov rsi, r12
    call sb_push_cstr
    lea rdi, [rip + cd_tmp2]
    lea rsi, [rip + .Leq]
    call sb_push_cstr
    lea rdi, [rip + cd_tmp2]
    mov rsi, r13
    mov rdx, r14
    call sb_push
    lea rdi, [rip + cd_tmp2]
    mov esi, 10
    call sb_push_byte
    xor r15d, r15d              # 1: the line goes
    test r14, r14
    jnz 1f
    cmp dword ptr [rsp], 0
    jne 1f
    mov r15d, 1
1:  mov rdi, r12
    call strlen
    mov rdi, rbx
    mov rsi, r12
    mov rdx, rax
    call kv_find
    cmp rax, -1
    je 5f
    mov [rsp + 8], rdx          # replace [rax, rdx)
    lea rdi, [rip + cd_tmp]
    push rax
    push rax
    call sb_clear
    pop rax
    pop rax
    push rax
    push rax
    lea rdi, [rip + cd_tmp]
    mov rsi, [rbx + SB_ptr]
    mov rdx, rax
    call sb_push
    pop rax
    pop rax
    test r15d, r15d
    jnz 2f
    lea rdi, [rip + cd_tmp]
    mov rsi, [rip + cd_tmp2 + SB_ptr]
    mov rdx, [rip + cd_tmp2 + SB_len]
    call sb_push
2:  mov rcx, [rsp + 8]
    lea rdi, [rip + cd_tmp]
    mov rsi, [rbx + SB_ptr]
    add rsi, rcx
    mov rdx, [rbx + SB_len]
    sub rdx, rcx
    call sb_push
    mov rdi, rbx
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call cd_sbset
    jmp 9f
5:  test r15d, r15d
    jnz 9f
    mov rdi, rbx                # added at the end (after the last line's newline)
    call cd_trim
    mov rdi, rbx
    mov rsi, [rip + cd_tmp2 + SB_ptr]
    mov rdx, [rip + cd_tmp2 + SB_len]
    call sb_push
9:  EPILOGUE

# kv_setc(lines SB, key cstr, value cstr)
kv_setc:
    PROLOGUE
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov rdi, rdx
    call strlen
    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    mov rcx, rax
    mov r8d, 1
    call kv_set
    EPILOGUE

# kv_del(lines SB, key cstr)
kv_del:
    xor edx, edx
    xor ecx, ecx
    xor r8d, r8d
    jmp kv_set

# env_text(lines SB, out SB): its env.NAME = value lines as "NAME=value; NAME2=value2"
env_text:
    PROLOGUE
    mov rbx, rdi
    mov r12, rsi
    mov rdi, r12
    call sb_clear
    xor r13d, r13d
1:  cmp r13, [rbx + SB_len]
    jae 9f
    mov r14, r13
2:  cmp r14, [rbx + SB_len]
    jae 3f
    mov rax, [rbx + SB_ptr]
    cmp byte ptr [rax + r14], 10
    je 3f
    inc r14
    jmp 2b
3:  mov rdi, [rbx + SB_ptr]
    lea rsi, [rdi + r14]
    add rdi, r13
    call kv_line
    test rax, rax
    jz 5f
    cmp rdx, 5
    jb 5f
    cmp dword ptr [rax], 0x2e766e65     # "env."
    jne 5f
    mov r15, rax
    push rcx
    push r8
    cmp qword ptr [r12 + SB_len], 0
    je 4f
    mov rdi, r12
    lea rsi, [rip + .Lsemi]
    push rdx
    push rdx
    call sb_push_cstr
    pop rdx
    pop rdx
4:  mov rdi, r12
    lea rsi, [r15 + 4]
    sub rdx, 4
    call sb_push
    mov rdi, r12
    mov esi, '='
    call sb_push_byte
    pop r8
    pop rcx
    mov rdi, r12
    mov rsi, rcx
    mov rdx, r8
    call sb_push
5:  lea r13, [r14 + 1]
    jmp 1b
9:  EPILOGUE

# env_apply(lines SB, ptr, len): its env.* lines become those of "NAME=value; NAME2=value2"
env_apply:
    PROLOGUE 16
    mov rbx, rdi
    mov [rsp], rsi
    mov [rsp + 8], rdx
    # the old ones go: rebuilt without them
    lea rdi, [rip + cd_out]
    call sb_clear
    xor r13d, r13d
1:  cmp r13, [rbx + SB_len]
    jae 4f
    mov r14, r13
2:  cmp r14, [rbx + SB_len]
    jae 3f
    mov rax, [rbx + SB_ptr]
    cmp byte ptr [rax + r14], 10
    je 3f
    inc r14
    jmp 2b
3:  mov rdi, [rbx + SB_ptr]
    lea rsi, [rdi + r14]
    add rdi, r13
    call kv_line
    test rax, rax
    jz 31f
    cmp rdx, 5
    jb 31f
    cmp dword ptr [rax], 0x2e766e65
    je 32f
31: mov rsi, [rbx + SB_ptr]     # kept, with its newline
    add rsi, r13
    lea rdx, [r14 + 1]
    cmp rdx, [rbx + SB_len]
    jbe 311f
    mov rdx, [rbx + SB_len]
311: sub rdx, r13
    lea rdi, [rip + cd_out]
    call sb_push
32: lea r13, [r14 + 1]
    jmp 1b
4:  mov rdi, rbx
    mov rsi, [rip + cd_out + SB_ptr]
    mov rdx, [rip + cd_out + SB_len]
    call cd_sbset
    # the new ones: each NAME=value between semicolons
    mov r12, [rsp]
    mov r13, r12
    add r13, [rsp + 8]
5:  cmp r12, r13
    jae 9f
    mov r14, r12
6:  cmp r14, r13
    jae 7f
    cmp byte ptr [r14], ';'
    je 7f
    inc r14
    jmp 6b
7:  mov rdi, r12                # trim
71: cmp rdi, r14
    jae 78f
    cmp byte ptr [rdi], ' '
    jne 72f
    inc rdi
    jmp 71b
72: mov rsi, rdi                # the =
73: cmp rsi, r14
    jae 78f
    cmp byte ptr [rsi], '='
    je 74f
    inc rsi
    jmp 73b
74: mov r15, rsi
    lea rdi, [rip + cd_tmp]     # the key: "env.NAME"
    push rdi
    push rsi
    call sb_clear
    pop rsi
    pop rdi
    mov rdi, r12
75: cmp byte ptr [rdi], ' '
    jne 76f
    inc rdi
    jmp 75b
76: mov rcx, r15
761: cmp rcx, rdi
    jbe 762f
    cmp byte ptr [rcx - 1], ' '
    jne 762f
    dec rcx
    jmp 761b
762: cmp rcx, rdi
    je 78f
    push rdi
    push rcx
    lea rdi, [rip + cd_tmp]
    lea rsi, [rip + .Lenvp]
    call sb_push_cstr
    pop rcx
    pop rsi
    sub rcx, rsi
    mov rdx, rcx
    lea rdi, [rip + cd_tmp]
    call sb_push
    lea rdi, [rip + cd_tmp]
    call cd_z
    lea rdi, [rip + cd_keyb]    # its own copy: kv_set uses cd_tmp
    mov rsi, rax
    push rsi
    push rsi
    call sb_clear
    pop rsi
    pop rsi
    lea rdi, [rip + cd_keyb]
    call sb_push_cstr
    lea rdi, [rip + cd_keyb]
    call cd_z
    mov [rsp], rax              # the key (cstr)
    lea rcx, [r15 + 1]          # the value, trimmed
77: cmp rcx, r14
    jae 771f
    cmp byte ptr [rcx], ' '
    jne 771f
    inc rcx
    jmp 77b
771: mov rdx, r14
772: cmp rdx, rcx
    jbe 773f
    cmp byte ptr [rdx - 1], ' '
    jne 773f
    dec rdx
    jmp 772b
773: sub rdx, rcx               # rcx the value, rdx its length
    mov rdi, rbx
    mov rsi, [rsp]
    xchg rcx, rdx               # kv_set(lines, key, ptr, len, keep)
    mov r8d, 1
    call kv_set
78: lea r12, [r14 + 1]
    jmp 5b
9:  EPILOGUE

# ---------------- the selected configuration ----------------

# cd_type(i, out SB): its type ("compound" for a compound one, "" for none)
cd_type:
    PROLOGUE 16
    mov [rsp], edi
    mov r12, rsi
    call cd_rec
    lea rbx, [rax + SB_SIZE]
    mov rdi, r12
    call sb_clear
    mov rdi, rbx
    lea rsi, [rip + .Lk_compound]
    call kv_get
    test rax, rax
    jz 1f
    mov rdi, r12
    lea rsi, [rip + .Lk_compound]
    call sb_push_cstr
    jmp 9f
1:  mov rdi, rbx                # a task (task = shell | node | python)
    lea rsi, [rip + .Lk_task]
    call kv_get
    test rax, rax
    jz 2f
    mov rdi, r12
    lea rsi, [rip + .Lk_task]
    call sb_push_cstr
    jmp 9f
2:  mov edi, [rsp]              # an environment ([env: NAME])
    call cd_isenv
    test eax, eax
    jz 3f
    mov rdi, r12
    lea rsi, [rip + .Lw_environment]
    call sb_push_cstr
    jmp 9f
3:  mov rdi, rbx
    lea rsi, [rip + .Lk_type]
    call kv_get
    test rax, rax
    jz 9f
    mov rdi, r12
    mov rsi, rax
    call sb_push
9:  mov rdi, r12
    call cd_z
    EPILOGUE

# cd_dbg(i) -> eax its debugger's index, -1 none
cd_dbg:
    PROLOGUE
    lea rsi, [rip + cd_tmp]
    call cd_type
    mov rdi, [rip + cd_tmp + SB_ptr]
    mov rsi, [rip + cd_tmp + SB_len]
    test rsi, rsi
    jz 8f
    call dbg_by_type
    EPILOGUE
8:  mov eax, -1
    EPILOGUE

# cd_kind_icon(i) -> eax its icon, edx its color slot: attach a plug, a test a beaker, else play
cd_kind_icon:
    PROLOGUE 16
    mov [rsp], edi
    call cd_rec
    lea rbx, [rax + SB_SIZE]
    mov rdi, rbx
    lea rsi, [rip + .Lk_task]
    call kv_get
    test rax, rax
    jz 81f
    mov eax, IC_TERMINAL
    mov edx, T_ACCENT
    EPILOGUE
81: mov edi, [rsp]              # an environment: a check on the active one
    call cd_env_is_active
    cmp eax, 0
    jl 82f
    mov edx, T_MUTED
    mov ecx, eax
    mov eax, IC_SLIDERS
    test ecx, ecx
    jz 811f
    mov eax, IC_CHECK
    mov edx, T_SUCCESS
811: EPILOGUE
82:
    mov rdi, rbx
    lea rsi, [rip + .Lk_request]
    lea rdx, [rip + .Lw_attach]
    call kv_is
    test eax, eax
    jz 1f
    mov eax, IC_CFG_ATTACH
    mov edx, T_WARNING
    EPILOGUE
1:  mov rdi, rbx
    lea rsi, [rip + .Lk_mode]
    lea rdx, [rip + .Lw_test]
    call kv_is
    test eax, eax
    jnz 2f
    mov rdi, rbx
    lea rsi, [rip + .Lk_module]
    lea rdx, [rip + .Lw_pytest]
    call kv_is
    test eax, eax
    jz 3f
2:  mov eax, IC_BEAKER
    mov edx, T_SUCCESS
    EPILOGUE
3:  mov rdi, rbx
    lea rsi, [rip + .Lk_compound]
    call kv_get
    test rax, rax
    jz 4f
    mov eax, IC_LIST
    mov edx, T_ACCENT
    EPILOGUE
4:  mov eax, IC_PLAY
    mov edx, T_SUCCESS
    EPILOGUE

# cd_field(kind, key cstr, label cstr or 0, option): a field at the end of the list
cd_field:
    PROLOGUE
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    mov r15d, ecx
    mov ebx, [rip + cd_nf]
    cmp ebx, CD_F_MAX
    jae 9f
    inc dword ptr [rip + cd_nf]
    lea rax, [rip + cd_fkind]
    mov [rax + rbx*4], r12d
    lea rax, [rip + cd_fopt]
    mov [rax + rbx*4], r15d
    lea rax, [rip + cd_flab]
    mov [rax + rbx*8], r14
    mov rax, [rip + cd_nextph]
    lea rcx, [rip + cd_fph]
    mov [rcx + rbx*8], rax
    mov qword ptr [rip + cd_nextph], 0
    mov rax, [rip + cd_nexthint]
    lea rcx, [rip + cd_fhint]
    mov [rcx + rbx*8], rax
    mov qword ptr [rip + cd_nexthint], 0
    imul rdi, rbx, CD_KEY_MAX
    lea rax, [rip + cd_fkey]
    add rdi, rax
    mov rsi, r13
    mov edx, CD_KEY_MAX - 1
1:  test edx, edx               # copy the key (cut to fit)
    jz 2f
    movzx eax, byte ptr [rsi]
    mov [rdi], al
    test eax, eax
    jz 9f
    inc rsi
    inc rdi
    dec edx
    jmp 1b
2:  mov byte ptr [rdi], 0
9:  EPILOGUE

# cd_fkeyp(k) -> rax field k's key (cstr)
cd_fkeyp:
    imul rax, rdi, CD_KEY_MAX
    lea rcx, [rip + cd_fkey]
    add rax, rcx
    ret

# cd_tfp(k) -> rax field k's TF
cd_tfp:
    imul rax, rdi, TF_SIZE
    lea rcx, [rip + cd_tf]
    add rax, rcx
    ret

# cd_std(ptr, len) -> eax 1 for a key the form shows on its own (not as an option)
cd_std:
    PROLOGUE
    mov r12, rdi
    mov r13, rsi
    lea rbx, [rip + std_keys]
1:  mov rdx, [rbx]
    test rdx, rdx
    jz 8f
    mov rdi, r12
    mov rsi, r13
    call str_eq_cstr
    test eax, eax
    jnz 9f
    add rbx, 8
    jmp 1b
8:  mov rbx, [rip + cd_stdx]    # a task's or an input's
    test rbx, rbx
    jz 82f
81: mov rdx, [rbx]
    test rdx, rdx
    jz 82f
    mov rdi, r12
    mov rsi, r13
    call str_eq_cstr
    test eax, eax
    jnz 9f
    add rbx, 8
    jmp 81b
82: mov rdi, r12                # env (declared as a map) and env.NAME are the environment's
    mov rsi, r13
    lea rdx, [rip + .Lk_env]
    call str_eq_cstr
    test eax, eax
    jnz 9f
    xor eax, eax
    cmp r13, 5
    jb 9f
    cmp dword ptr [r12], 0x2e766e65
    jne 9f
    mov eax, 1
9:  EPILOGUE

# cd_layout(): the selected configuration's fields, their texts loaded
cd_layout:
    PROLOGUE 32
    mov dword ptr [rip + cd_nf], 0
    mov dword ptr [rip + cd_vfield], -1
    mov qword ptr [rip + cd_stdx], 0
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    call cd_rec
    mov rbx, rax
    lea r12, [rbx + SB_SIZE]
    mov rdi, r12
    lea rsi, [rip + .Lk_request]
    lea rdx, [rip + .Lw_attach]
    call kv_is
    mov [rip + cd_attach], eax
    mov edi, CK_NAME
    lea rsi, [rip + .Lempty]
    lea rdx, [rip + .Ll_name]
    xor ecx, ecx
    call cd_field
    mov edi, [rip + cd_sel]     # an environment: its variables
    call cd_isenv
    mov [rip + cd_vmode], eax
    test eax, eax
    jz 102f
    lea rax, [rip + .Lh_vars]
    mov [rip + cd_nexthint], rax
    mov edi, CK_VARS
    lea rsi, [rip + .Lempty]
    lea rdx, [rip + .Ll_vars]
    xor ecx, ecx
    call cd_field
    mov eax, [rip + cd_nf]
    dec eax
    mov [rip + cd_vfield], eax
    jmp 7f
102: mov rdi, r12               # a task: what it runs, its arguments, folder and environment
    lea rsi, [rip + .Lk_task]
    call kv_get
    test rax, rax
    jz 10f
    lea rax, [rip + task_keys]
    mov [rip + cd_stdx], rax
    mov rdi, r12
    call cd_taskkind
    lea rdx, [rip + .Ll_command]
    lea rcx, [rip + .Lph_command]
    test eax, eax
    jz 101f
    lea rdx, [rip + .Ll_script]
    lea rcx, [rip + .Lph_script]
101: mov [rip + cd_nextph], rcx
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_command]
    xor ecx, ecx
    call cd_field
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_args]
    lea rdx, [rip + .Ll_args]
    xor ecx, ecx
    call cd_field
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_cwd]
    lea rdx, [rip + .Ll_cwd]
    xor ecx, ecx
    call cd_field
    lea rax, [rip + .Lh_env]
    mov [rip + cd_nexthint], rax
    mov edi, CK_VARS
    lea rsi, [rip + .Lempty]
    lea rdx, [rip + .Ll_env]
    xor ecx, ecx
    call cd_field
    mov eax, [rip + cd_nf]
    dec eax
    mov [rip + cd_vfield], eax
    jmp 5f
10: # what it runs or attaches to
    mov rdi, r12
    lea rsi, [rip + .Lk_compound]
    call kv_get
    test rax, rax
    jz 1f
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_compound]
    lea rdx, [rip + .Ll_compound]
    xor ecx, ecx
    call cd_field
    jmp 5f
1:  cmp dword ptr [rip + cd_attach], 0
    je 2f
    lea r13, [rip + attach_keys]   # the first attach key it has, else server
11: mov rsi, [r13]
    test rsi, rsi
    jz 12f
    mov rdi, r12
    call kv_get
    test rax, rax
    jnz 13f
    add r13, 16
    jmp 11b
12: lea r13, [rip + attach_keys]
13: mov edi, CK_TEXT
    mov rsi, [r13]
    mov rdx, [r13 + 8]
    xor ecx, ecx
    call cd_field
    jmp 4f
2:  mov rdi, r12                # launch: module when it has one, else program
    lea rsi, [rip + .Lk_module]
    call kv_get
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_program]
    lea rdx, [rip + .Ll_program]
    test rax, rax
    jz 21f
    lea rsi, [rip + .Lk_module]
    lea rdx, [rip + .Ll_module]
21: xor ecx, ecx
    call cd_field
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_args]
    lea rdx, [rip + .Ll_args]
    xor ecx, ecx
    call cd_field
    mov edi, [rip + cd_sel]     # Build flags, when the debugger declares them (Delve's buildFlags)
    call cd_dbg
    test eax, eax
    js 22f
    mov edi, eax
    lea rsi, [rip + .Lk_buildFlags]
    mov edx, 10
    call dbg_attr
    test rax, rax
    jz 22f
    lea rax, [rip + .Lph_buildflags]
    mov [rip + cd_nextph], rax
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_buildFlags]
    lea rdx, [rip + .Ll_buildflags]
    xor ecx, ecx
    call cd_field
22:
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_cwd]
    lea rdx, [rip + .Ll_cwd]
    xor ecx, ecx
    call cd_field
    lea rax, [rip + .Lh_env]
    mov [rip + cd_nexthint], rax
    mov edi, CK_VARS
    lea rsi, [rip + .Lempty]
    lea rdx, [rip + .Ll_env]
    xor ecx, ecx
    call cd_field
    mov eax, [rip + cd_nf]
    dec eax
    mov [rip + cd_vfield], eax
    lea rax, [rip + .Lph_envfile]
    mov [rip + cd_nextph], rax
    lea rax, [rip + .Lh_envfile]
    mov [rip + cd_nexthint], rax
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_envFile]
    lea rdx, [rip + .Ll_envfile]
    xor ecx, ecx
    call cd_field
4:  lea rax, [rip + .Lph_logfile]  # logFile (launch and attach)
    mov [rip + cd_nextph], rax
    lea rax, [rip + .Lh_logfile]
    mov [rip + cd_nexthint], rax
    mov edi, CK_TEXT
    lea rsi, [rip + .Lk_logFile]
    lea rdx, [rip + .Ll_logfile]
    xor ecx, ecx
    call cd_field
    mov edi, CK_STEPS           # before and after: tasks, in order (launch and attach)
    lea rsi, [rip + .Lk_before]
    lea rdx, [rip + .Ll_before]
    xor ecx, ecx
    call cd_field
    mov edi, CK_STEPS
    lea rsi, [rip + .Lk_after]
    lea rdx, [rip + .Ll_after]
    xor ecx, ecx
    call cd_field
5:  # the options: every other key, in the section's order
    mov edi, [rip + cd_sel]
    call cd_dbg
    mov [rsp + 16], eax         # the debugger (its declared bools are checkboxes)
    xor r13d, r13d
51: cmp r13, [r12 + SB_len]
    jae 7f
    mov r14, r13
52: cmp r14, [r12 + SB_len]
    jae 53f
    mov rax, [r12 + SB_ptr]
    cmp byte ptr [rax + r14], 10
    je 53f
    inc r14
    jmp 52b
53: mov rdi, [r12 + SB_ptr]
    lea rsi, [rdi + r14]
    add rdi, r13
    call kv_line
    test rax, rax
    jz 59f
    cmp rdx, CD_KEY_MAX - 1
    jae 59f
    mov [rsp], rax
    mov [rsp + 8], rdx
    mov rdi, rax
    mov rsi, rdx
    call cd_std
    test eax, eax
    jnz 59f
    lea rdi, [rip + cd_tmp]     # the key as a cstr
    mov rsi, [rsp]
    mov rdx, [rsp + 8]
    call cd_sbset
    lea rdi, [rip + cd_tmp]
    call cd_z
    mov r15, rax
    mov ebx, CK_TEXT            # a bool the debugger declares: a checkbox
    mov eax, [rsp + 16]
    test eax, eax
    js 54f
    mov edi, eax
    mov rsi, [rsp]
    mov rdx, [rsp + 8]
    call dbg_attr
    test rax, rax
    jz 54f
    mov rdi, rax
    mov rsi, rdx
    lea rdx, [rip + .Lw_bool]
    call str_eq_cstr
    test eax, eax
    jz 54f
    mov ebx, CK_BOOL
54: mov rdi, r15                # its label: a known one's, else the key
    call opt_label
    mov rdx, rax
    mov edi, ebx
    mov rsi, r15
    mov ecx, 1
    call cd_field
59: lea r13, [r14 + 1]
    jmp 51b
7:  # the texts
    xor ebx, ebx
71: cmp ebx, [rip + cd_nf]
    jae 9f
    mov edi, ebx
    call cd_tfp
    mov r13, rax
    lea eax, [rbx + ID_CD_FIELD]
    mov [r13 + TF_id], eax
    lea rax, [rip + cd_fkind]
    mov eax, [rax + rbx*4]
    cmp eax, CK_NAME
    jne 72f
    mov edi, [rip + cd_sel]
    call cd_rec
    mov rsi, [rax + SB_ptr]
    mov rdx, [rax + SB_len]
    cmp dword ptr [rip + cd_vmode], 0   # an environment: without "env: "
    je 711f
    add rsi, 5
    sub rdx, 5
711: mov rdi, r13
    call tf_set
    jmp 79f
72: cmp eax, CK_VARS
    jne 721f
    mov rdi, r12
    call cd_vars_load
    mov rdi, r13                # its own field holds nothing
    xor esi, esi
    xor edx, edx
    call tf_set
    jmp 79f
721: cmp eax, CK_ENV
    jne 73f
    mov rdi, r12
    lea rsi, [rip + cd_tmp]
    call env_text
    mov rdi, r13
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call tf_set
    jmp 79f
73: mov edi, ebx
    call cd_fkeyp
    mov rdi, r12
    mov rsi, rax
    call kv_get
    mov rdi, r13
    mov rsi, rax
    call tf_set
79: mov qword ptr [r13 + TF_cur], 0    # shown from the start
    mov qword ptr [r13 + TF_anchor], 0
    mov dword ptr [r13 + TF_scroll], 0
    inc ebx
    jmp 71b
9:  mov eax, [rip + cd_focus]   # the keys stay in a field that still exists
    cmp eax, [rip + cd_nf]
    jbe 91f
    mov dword ptr [rip + cd_focus], 0
91: EPILOGUE

# opt_label(key cstr) -> rax a label for an option the form knows, else 0 (its key)
opt_label:
    PROLOGUE
    mov rbx, rdi
    lea r12, [rip + opt_labels]
1:  mov rsi, [r12]
    test rsi, rsi
    jz 8f
    mov rdi, rbx
    call strcmp_eq
    test eax, eax
    jnz 2f
    add r12, 16
    jmp 1b
2:  mov rax, [r12 + 8]
    EPILOGUE
8:  xor eax, eax
    EPILOGUE

# cd_apply(): the fields' texts into the selected configuration
cd_apply:
    PROLOGUE
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    cmp edi, [rip + cd_n]
    jae 9f
    call cd_rec
    mov r12, rax
    lea r13, [r12 + SB_SIZE]
    xor ebx, ebx
1:  cmp ebx, [rip + cd_nf]
    jae 8f
    mov edi, ebx
    call cd_tfp
    mov rdi, rax
    call tf_text
    mov r14, rax
    mov r15, rdx
    lea rax, [rip + cd_fkind]
    mov eax, [rax + rbx*4]
    cmp eax, CK_BOOL
    je 7f
    cmp eax, CK_NAME
    jne 2f
    test r15, r15               # a name: never empty
    jz 7f
    mov edi, [rip + cd_sel]
    call cd_isenv
    push rax
    push rax
    mov rdi, r12
    mov rsi, r14
    mov rdx, r15
    call cd_sbset
    pop rax
    pop rax
    test eax, eax               # an environment keeps "env: "
    jz 7f
    lea rdi, [rip + cd_tmp2]
    lea rsi, [rip + .Lenvp_hdr]
    call sb_set_cstr_cd
    lea rdi, [rip + cd_tmp2]
    mov rsi, [r12 + SB_ptr]
    mov rdx, [r12 + SB_len]
    call sb_push
    mov rdi, r12
    mov rsi, [rip + cd_tmp2 + SB_ptr]
    mov rdx, [rip + cd_tmp2 + SB_len]
    call cd_sbset
    jmp 7f
2:  cmp eax, CK_VARS
    jne 21f
    mov rdi, r13
    call cd_vars_apply
    jmp 7f
21: cmp eax, CK_ENV
    jne 3f
    mov rdi, r13
    mov rsi, r14
    mov rdx, r15
    call env_apply
    jmp 7f
3:  mov edi, ebx                # a key: an option keeps an empty value, the others go
    call cd_fkeyp
    mov rsi, rax
    lea rax, [rip + cd_fopt]
    mov r8d, [rax + rbx*4]
    mov rdi, r13
    mov rdx, r14
    mov rcx, r15
    call kv_set
7:  inc ebx
    jmp 1b
8:  call cd_rebuild
9:  EPILOGUE

# cd_select(i): the fields applied, that configuration selected
cd_select:
    PROLOGUE
    mov ebx, edi
    cmp ebx, [rip + cd_sel]
    je 9f
    call cd_apply
    mov [rip + cd_sel], ebx
    mov dword ptr [rip + cd_fscroll], 0
    call cd_layout
    call cd_cursor
9:  EPILOGUE

# ---------------- the tree ----------------

# cd_rebuild(): the groups (each debugger, in the order the file names them) and their configurations
cd_rebuild:
    PROLOGUE 32
    cmp qword ptr [rip + cd_tree], 0
    jne 1f
    lea rdi, [rip + cd_tree_ops]
    xor esi, esi
    call tree_new
    mov [rip + cd_tree], rax
1:  lea rdi, [rip + cd_types]
    call sb_clear
    xor ebx, ebx                # the types, each once
2:  cmp ebx, [rip + cd_n]
    jae 4f
    mov edi, ebx
    lea rsi, [rip + cd_tmp]
    call cd_type
    mov rdi, [rip + cd_tmp + SB_ptr]  # Tasks and Environments come last, always
    mov rsi, [rip + cd_tmp + SB_len]
    lea rdx, [rip + .Lk_task]
    call str_eq_cstr
    test eax, eax
    jnz 3f
    mov rdi, [rip + cd_tmp + SB_ptr]
    mov rsi, [rip + cd_tmp + SB_len]
    lea rdx, [rip + .Lw_environment]
    call str_eq_cstr
    test eax, eax
    jnz 3f
    call types_has
    test eax, eax
    jnz 3f
    lea rdi, [rip + cd_types]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call sb_push
    lea rdi, [rip + cd_types]
    mov esi, 10
    call sb_push_byte
3:  inc ebx
    jmp 2b
4:  lea rdi, [rip + cd_types]
    lea rsi, [rip + .Ltypes_tail]
    call sb_push_cstr
    mov rdi, [rip + cd_tree]    # the groups
    xor esi, esi
    call tree_kids_begin
    mov r12, [rip + cd_types + SB_ptr]
    mov r13, r12
    add r13, [rip + cd_types + SB_len]
5:  cmp r12, r13
    jae 6f
    mov r14, r12
51: cmp byte ptr [r14], 10
    je 52f
    inc r14
    jmp 51b
52: lea rdi, [rip + cd_tmp]     # id "t:TYPE"
    call sb_clear
    lea rdi, [rip + cd_tmp]
    lea rsi, [rip + .Lid_t]
    call sb_push_cstr
    lea rdi, [rip + cd_tmp]
    mov rsi, r12
    mov rdx, r14
    sub rdx, r12
    call sb_push
    mov rdi, r12                # its label: the debugger's title, else the type
    mov rsi, r14
    sub rsi, r12
    call type_title
    mov [rsp], rax
    mov rdi, rax
    call strlen
    mov r8, rax
    mov rdi, [rip + cd_tree]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    mov rcx, [rsp]
    mov r9d, KIDS_OPEN
    call tree_kid
    cmp eax, -1
    je 53f
    mov [rsp + 8], eax          # its icon: a bug, a terminal for Tasks, sliders for Inputs
    mov dword ptr [rsp + 12], IC_DBG_BUG
    mov rdi, r12
    mov rsi, r14
    sub rsi, r12
    lea rdx, [rip + .Lk_task]
    call str_eq_cstr
    test eax, eax
    jz 531f
    mov dword ptr [rsp + 12], IC_TERMINAL
531: mov rdi, r12
    mov rsi, r14
    sub rsi, r12
    lea rdx, [rip + .Lw_environment]
    call str_eq_cstr
    test eax, eax
    jz 532f
    mov dword ptr [rsp + 12], IC_SLIDERS
532: mov rdi, [rip + cd_tree]
    mov esi, [rsp + 8]
    mov edx, [rsp + 12]
    mov ecx, T_MUTED
    call tree_set_icon
53: lea r12, [r14 + 1]
    jmp 5b
6:  mov rdi, [rip + cd_tree]
    xor esi, esi
    call tree_kids_end
    # each group's configurations
    mov r12, [rip + cd_types + SB_ptr]
7:  cmp r12, r13
    jae 9f
    mov r14, r12
71: cmp byte ptr [r14], 10
    je 72f
    inc r14
    jmp 71b
72: lea rdi, [rip + cd_tmp]
    call sb_clear
    lea rdi, [rip + cd_tmp]
    lea rsi, [rip + .Lid_t]
    call sb_push_cstr
    lea rdi, [rip + cd_tmp]
    mov rsi, r12
    mov rdx, r14
    sub rdx, r12
    call sb_push
    mov rdi, [rip + cd_tree]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call tree_find
    cmp eax, 0
    jle 79f
    mov [rsp + 8], eax          # the group's node
    mov rdi, [rip + cd_tree]
    mov esi, eax
    call tree_kids_begin
    xor ebx, ebx
73: cmp ebx, [rip + cd_n]
    jae 78f
    mov edi, ebx
    lea rsi, [rip + cd_tmp2]
    call cd_type
    mov rdi, [rip + cd_tmp2 + SB_ptr]
    mov rsi, [rip + cd_tmp2 + SB_len]
    mov rdx, r12
    mov rcx, r14
    sub rcx, r12
    call str_eq
    test eax, eax
    jz 77f
    lea rdi, [rip + cd_tmp]     # id "c:N"
    call sb_clear
    lea rdi, [rip + cd_tmp]
    lea rsi, [rip + .Lid_c]
    call sb_push_cstr
    lea rdi, [rip + cd_tmp]
    mov esi, ebx
    call sb_push_u64
    mov edi, ebx
    call cd_rec
    mov r15, rax
    mov rdi, [rip + cd_tree]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    mov rcx, [r15 + SB_ptr]
    mov r8, [r15 + SB_len]
    mov edi, ebx                # an environment: its name without "env: "
    push rcx
    push r8
    call cd_isenv
    pop r8
    pop rcx
    test eax, eax
    jz 731f
    add rcx, 5
    sub r8, 5
731: mov r9d, KIDS_LEAF
    mov rdi, [rip + cd_tree]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call tree_kid
    cmp eax, -1
    je 77f
    mov [rsp + 12], eax
    mov rdi, [rip + cd_tree]
    mov esi, eax
    lea edx, [rbx + 1]
    call tree_set_user
    mov edi, ebx
    call cd_kind_icon
    mov ecx, edx
    mov edx, eax
    mov rdi, [rip + cd_tree]
    mov esi, [rsp + 12]
    call tree_set_icon
77: inc ebx
    jmp 73b
78: mov rdi, [rip + cd_tree]
    xor esi, esi
    call tree_kids_end
79: lea r12, [r14 + 1]
    jmp 7b
9:  mov dword ptr [rip + g_dirty], 1
    EPILOGUE

# types_has() -> eax 1 when cd_types lists cd_tmp's type
types_has:
    PROLOGUE
    mov r12, [rip + cd_types + SB_ptr]
    mov r13, r12
    add r13, [rip + cd_types + SB_len]
1:  cmp r12, r13
    jae 8f
    mov r14, r12
2:  cmp byte ptr [r14], 10
    je 3f
    inc r14
    jmp 2b
3:  mov rdi, r12
    mov rsi, r14
    sub rsi, r12
    mov rdx, [rip + cd_tmp + SB_ptr]
    mov rcx, [rip + cd_tmp + SB_len]
    call str_eq
    test eax, eax
    jnz 9f
    lea r12, [r14 + 1]
    jmp 1b
8:  xor eax, eax
9:  EPILOGUE

# type_title(ptr, len) -> rax a cstr: the debugger's title, "Compound", or the type (cd_title)
type_title:
    PROLOGUE
    mov r12, rdi
    mov r13, rsi
    lea rdi, [rip + cd_title]
    call sb_clear
    test r13, r13
    jnz 1f
    lea rax, [rip + .Ll_notype]
    EPILOGUE
1:  mov rdi, r12
    mov rsi, r13
    lea rdx, [rip + .Lk_compound]
    call str_eq_cstr
    test eax, eax
    jz 2f
    lea rax, [rip + .Ll_compoundg]
    EPILOGUE
2:  mov rdi, r12
    mov rsi, r13
    lea rdx, [rip + .Lk_task]
    call str_eq_cstr
    test eax, eax
    jz 21f
    lea rax, [rip + .Ll_tasksg]
    EPILOGUE
21: mov rdi, r12
    mov rsi, r13
    lea rdx, [rip + .Lw_environment]
    call str_eq_cstr
    test eax, eax
    jz 22f
    lea rax, [rip + .Ll_envsg]
    EPILOGUE
22: mov rdi, r12
    mov rsi, r13
    call dbg_by_type
    test eax, eax
    js 3f
    mov edi, eax
    call dbg_row
    mov rax, [rax + DBG_title]
    test rax, rax
    jz 3f
    EPILOGUE
3:  lea rdi, [rip + cd_title]
    mov rsi, r12
    mov rdx, r13
    call sb_push
    lea rdi, [rip + cd_title]
    call cd_z
    EPILOGUE

# cd_cursor(): the tree's cursor on the selected configuration
cd_cursor:
    PROLOGUE
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    lea rdi, [rip + cd_tmp]
    call sb_clear
    lea rdi, [rip + cd_tmp]
    lea rsi, [rip + .Lid_c]
    call sb_push_cstr
    lea rdi, [rip + cd_tmp]
    mov esi, [rip + cd_sel]
    call sb_push_u64
    mov rdi, [rip + cd_tree]
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call tree_find
    cmp eax, 0
    jle 9f
    mov ebx, eax
    mov rdi, [rip + cd_tree]
    call tree_cursor
    cmp eax, ebx
    je 9f
    mov rdi, [rip + cd_tree]
    mov esi, ebx
    call tree_set_cursor
9:  EPILOGUE

# cd_tree_sel(ctx, tr): the tree's cursor moved: that configuration
cd_tree_sel:
    PROLOGUE
    mov rdi, [rip + cd_tree]
    call tree_cursor
    test eax, eax
    jle 9f
    mov rdi, [rip + cd_tree]
    mov esi, eax
    call tree_user
    test eax, eax
    jz 9f
    lea edi, [rax - 1]
    call cd_select
9:  EPILOGUE

# ---------------- opening, closing, the list's buttons ----------------

# cdlg_open(add): the file read, the configuration F5 starts selected (else the first); add 1 offers
#   the templates at once (Add Configuration)
FN cdlg_open
    PROLOGUE
    mov r12d, edi
    cmp qword ptr [rip + g_project], 0
    je 9f
    call cd_load
    mov dword ptr [rip + cd_open], 1
    mov dword ptr [rip + cd_focus], 0
    mov dword ptr [rip + cd_err], 0
    mov dword ptr [rip + cd_sel], -1
    mov dword ptr [rip + cd_fscroll], 0
    mov dword ptr [rip + cd_lastfocus], 0
    xor ebx, ebx                # the selected one: g_dsel's name
1:  cmp ebx, [rip + cd_n]
    jae 3f
    mov edi, ebx
    call cd_rec
    mov rdi, [rax + SB_ptr]
    mov rsi, [rax + SB_len]
    mov rdx, [rip + g_dsel + SB_ptr]
    mov rcx, [rip + g_dsel + SB_len]
    call str_eq
    test eax, eax
    jnz 2f
    inc ebx
    jmp 1b
2:  mov [rip + cd_sel], ebx
3:  cmp dword ptr [rip + cd_sel], 0
    jge 4f
    cmp dword ptr [rip + cd_n], 0
    je 4f
    mov dword ptr [rip + cd_sel], 0
4:  call cd_rebuild
    call cd_layout
    call cd_cursor
    mov [rip + cd_wantadd], r12d  # Add Configuration: + opens once the dialog is drawn
9:  mov dword ptr [rip + g_dirty], 1
    EPILOGUE

FN cdlg_is_open
    mov eax, [rip + cd_open]
    ret

# cmd_debug_edit_configurations: the dialog (Edit Configurations…)
FN cmd_debug_edit_configurations
    xor edi, edi
    jmp cdlg_open

# cmd_debug_new_configuration: the dialog with the templates offered (Add Configuration…)
FN cmd_debug_new_configuration
    mov edi, 1
    jmp cdlg_open

# cd_close(): the dialog goes (what was not saved is dropped)
cd_close:
    mov dword ptr [rip + cd_open], 0
    mov dword ptr [rip + cd_mkind], 0
    mov dword ptr [rip + g_dirty], 1
    ret

# cd_ok(): applied, saved, closed (it stays open when the file could not be written)
cd_ok:
    PROLOGUE
    call cd_apply
    call cd_save
    test eax, eax
    jz 9f
    call cd_close
9:  EPILOGUE

# cd_applybtn(): applied and saved
cd_applybtn:
    PROLOGUE
    call cd_apply
    call cd_save
    call cd_layout
    EPILOGUE

# cd_run(debug): saved, the selected configuration made F5's and started (Run: without debugging)
cd_run:
    PROLOGUE
    mov r12d, edi
    call cd_apply
    call cd_save
    test eax, eax
    jz 9f
    mov edi, [rip + cd_sel]
    test edi, edi
    js 8f
    call cd_rec
    mov rbx, rax
    lea rdi, [rip + g_dsel]
    call sb_clear
    lea rdi, [rip + g_dsel]
    mov rsi, [rbx + SB_ptr]
    mov rdx, [rbx + SB_len]
    call sb_push
    lea rdi, [rip + g_dsel]
    call cd_z
8:  call cd_close
    test r12d, r12d
    jz 81f
    call cmd_debug_start
    jmp 9f
81: call cmd_debug_run
9:  EPILOGUE
cd_run_plain:
    xor edi, edi
    jmp cd_run
cd_run_debug:
    mov edi, 1
    jmp cd_run

# cd_openfile(): applied and saved, the dialog closed, launch.ini in a tab
cd_openfile:
    PROLOGUE
    call cd_apply
    call cd_save
    call cd_close
    call cmd_debug_open_configurations
    EPILOGUE

# cdlg_add_template(ptr, len): a template's section ("[Name]" and its lines) becomes a new
#   configuration, named apart from the others, and the selected one
FN cdlg_add_template
    PROLOGUE 16
    mov r12, rdi
    lea r13, [rdi + rsi]
    cmp dword ptr [rip + cd_n], CD_MAX
    jae 9f
    call cd_apply
    cmp byte ptr [r12], '['
    jne 9f
    lea r14, [r12 + 1]          # the name
    mov r15, r14
1:  cmp r15, r13
    jae 9f
    cmp byte ptr [r15], ']'
    je 2f
    inc r15
    jmp 1b
2:  mov ebx, [rip + cd_n]
    inc dword ptr [rip + cd_n]
    mov edi, ebx
    call cd_rec
    mov [rsp], rax
    mov rdi, rax
    mov rsi, r14
    mov rdx, r15
    sub rdx, r14
    call cd_sbset
    mov edi, ebx
    call cd_unique
    mov rax, [rsp]              # its lines: the rest after the header's line
    lea rdi, [rax + SB_SIZE]
    call sb_clear
    mov rsi, r15
3:  cmp rsi, r13
    jae 4f
    cmp byte ptr [rsi], 10
    je 31f
    inc rsi
    jmp 3b
31: inc rsi
4:  mov rax, [rsp]
    lea rdi, [rax + SB_SIZE]
    mov rdx, r13
    sub rdx, rsi
    call sb_push
    mov rax, [rsp]
    lea rdi, [rax + SB_SIZE]
    call cd_trim
    mov dword ptr [rip + cd_dirty], 1
    mov [rip + cd_sel], ebx
    call cd_rebuild
    call cd_layout
    call cd_cursor
    mov dword ptr [rip + cd_focus], 1   # its name, to be typed
9:  EPILOGUE

# cd_unique(i): its name made unlike the others' (" (2)", " (3)" ... after it)
cd_unique:
    PROLOGUE 16
    mov r12d, edi
    mov dword ptr [rsp], 1      # the suffix tried
    mov edi, r12d
    call cd_rec
    mov r13, rax
    lea rdi, [rip + cd_tmp2]    # the name as it came
    mov rsi, [r13 + SB_ptr]
    mov rdx, [r13 + SB_len]
    call cd_sbset
1:  xor ebx, ebx
2:  cmp ebx, [rip + cd_n]
    jae 9f
    cmp ebx, r12d
    je 3f
    mov edi, ebx
    call cd_rec
    mov rdi, [rax + SB_ptr]
    mov rsi, [rax + SB_len]
    mov rdx, [r13 + SB_ptr]
    mov rcx, [r13 + SB_len]
    call str_eq
    test eax, eax
    jnz 4f
3:  inc ebx
    jmp 2b
4:  inc dword ptr [rsp]
    mov rdi, r13
    mov rsi, [rip + cd_tmp2 + SB_ptr]
    mov rdx, [rip + cd_tmp2 + SB_len]
    call cd_sbset
    mov rdi, r13
    lea rsi, [rip + .Lparen]
    call sb_push_cstr
    mov rdi, r13
    mov esi, [rsp]
    call sb_push_u64
    mov rdi, r13
    mov esi, ')'
    call sb_push_byte
    jmp 1b
9:  EPILOGUE

# cd_remove(): the selected configuration goes; the next one (else the one before) is selected
cd_remove:
    PROLOGUE
    mov ebx, [rip + cd_sel]
    test ebx, ebx
    js 9f
    cmp ebx, [rip + cd_n]
    jae 9f
    mov edi, ebx                # its buffers move to the end, the others up
    call cd_rec
    mov r12, rax
    lea rdi, [rip + cd_swapb]
    mov rsi, r12
    mov edx, CDR_SIZE
    call memcpy                 # (the SB headers: the buffers go with them)
    mov eax, [rip + cd_n]
    dec eax
    sub eax, ebx
    imul edx, eax, CDR_SIZE
    mov rdi, r12
    lea rsi, [r12 + CDR_SIZE]
    call memmove
    dec dword ptr [rip + cd_n]
    mov edi, [rip + cd_n]
    call cd_rec
    mov rdi, rax
    lea rsi, [rip + cd_swapb]
    mov edx, CDR_SIZE
    call memcpy
    mov eax, [rip + cd_n]
    cmp ebx, eax
    jb 1f
    lea ebx, [rax - 1]
1:  mov [rip + cd_sel], ebx
    mov dword ptr [rip + cd_dirty], 1
    mov dword ptr [rip + cd_focus], 0
    call cd_rebuild
    call cd_layout
    call cd_cursor
9:  EPILOGUE

# cd_copy(): a copy of the selected configuration after it, named apart, selected
cd_copy:
    PROLOGUE
    call cd_apply
    mov ebx, [rip + cd_sel]
    test ebx, ebx
    js 9f
    mov eax, [rip + cd_n]
    cmp eax, CD_MAX
    jae 9f
    inc dword ptr [rip + cd_n]
    mov edi, eax                # appended, then moved up after the original
    call cd_rec
    mov r13, rax
    mov edi, ebx
    call cd_rec
    mov r12, rax
    mov rdi, r13
    mov rsi, [r12 + SB_ptr]
    mov rdx, [r12 + SB_len]
    call cd_sbset
    lea rdi, [r13 + SB_SIZE]
    mov rsi, [r12 + SB_SIZE + SB_ptr]
    mov rdx, [r12 + SB_SIZE + SB_len]
    call cd_sbset
    mov eax, [rip + cd_n]
    lea r14d, [rax - 1]         # its index; moved up until it follows the original
1:  lea eax, [rbx + 1]
    cmp r14d, eax
    jbe 2f
    lea edi, [r14 - 1]
    mov esi, r14d
    call cd_swap
    dec r14d
    jmp 1b
2:  mov edi, r14d
    call cd_unique
    mov [rip + cd_sel], r14d
    mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
    call cd_cursor
9:  EPILOGUE

# cd_swap(i, j): two configurations change places
cd_swap:
    PROLOGUE
    mov r12d, edi
    mov r13d, esi
    mov edi, r12d
    call cd_rec
    mov rbx, rax
    mov edi, r13d
    call cd_rec
    mov r14, rax
    lea rdi, [rip + cd_swapb]
    mov rsi, rbx
    mov edx, CDR_SIZE
    call memcpy
    mov rdi, rbx
    mov rsi, r14
    mov edx, CDR_SIZE
    call memcpy
    mov rdi, r14
    lea rsi, [rip + cd_swapb]
    mov edx, CDR_SIZE
    call memcpy
    EPILOGUE

# cd_move(d): the selected configuration one place up (-1) or down (1)
cd_move:
    PROLOGUE
    mov r12d, edi
    call cd_apply
    mov ebx, [rip + cd_sel]
    test ebx, ebx
    js 9f
    lea r13d, [rbx + r12]
    test r13d, r13d
    js 9f
    cmp r13d, [rip + cd_n]
    jae 9f
    mov edi, ebx
    mov esi, r13d
    call cd_swap
    mov [rip + cd_sel], r13d
    mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
    call cd_cursor
9:  EPILOGUE
cd_up:
    mov edi, -1
    jmp cd_move
cd_down:
    mov edi, 1
    jmp cd_move

# cd_sort(): the configurations by name (bytes, the shorter first on a tie), the selection kept
cd_sort:
    PROLOGUE
    call cd_apply
    mov r15d, [rip + cd_sel]
1:  xor r14d, r14d              # swapped this pass
    mov ebx, 1
2:  cmp ebx, [rip + cd_n]
    jae 5f
    lea edi, [rbx - 1]
    call cd_rec
    mov r12, rax
    mov edi, ebx
    call cd_rec
    mov r13, rax
    mov rdi, [r12 + SB_ptr]     # compare the names
    mov rsi, [r13 + SB_ptr]
    mov rcx, [r12 + SB_len]
    mov rdx, [r13 + SB_len]
    cmp rcx, rdx
    cmova rcx, rdx
    xor eax, eax
3:  test rcx, rcx
    jz 31f
    movzx eax, byte ptr [rdi]
    movzx edx, byte ptr [rsi]
    sub eax, edx
    jnz 32f
    inc rdi
    inc rsi
    dec rcx
    jmp 3b
31: mov rax, [r12 + SB_len]
    sub rax, [r13 + SB_len]
32: test eax, eax
    jle 4f
    lea edi, [rbx - 1]          # out of order: swapped (the selection follows its configuration)
    mov esi, ebx
    call cd_swap
    mov r14d, 1
    lea eax, [rbx - 1]
    cmp r15d, eax
    jne 33f
    mov r15d, ebx
    jmp 4f
33: cmp r15d, ebx
    jne 4f
    lea r15d, [rbx - 1]
4:  inc ebx
    jmp 2b
5:  test r14d, r14d
    jnz 1b
    mov [rip + cd_sel], r15d
    mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
    call cd_cursor
    EPILOGUE

# cd_add(): the templates of every installed debugger offered (the palette over the dialog)
cd_add:
    PROLOGUE 16
    mov edi, 6
    call cd_menu_begin
    call dview_templates
    mov r12, [rax + SB_ptr]
    mov r13, r12
    add r13, [rax + SB_len]
    xor ebx, ebx                # rows: the item's index is the template's row
1:  cmp r12, r13
    jae 3f
    cmp ebx, CD_MENU_MAX - 2
    jae 3f
    mov r14, r12
2:  cmp r14, r13
    jae 21f
    cmp byte ptr [r14], 10
    je 21f
    inc r14
    jmp 2b
21: lea rdi, [rip + cd_tmp2]
    mov rsi, r12
    mov rdx, r14
    sub rdx, r12
    call cd_sbset
    lea rdi, [rip + cd_tmp2]
    call cd_z
    mov rdi, rax
    lea rsi, [rip + .Lempty]
    call cd_menu_item
    inc ebx
    lea r12, [r14 + 1]
    jmp 1b
3:  mov [rip + cd_ntpl], ebx
    lea rdi, [rip + .Lm_addtask]
    lea rsi, [rip + .Lempty]
    call cd_menu_item
    lea rdi, [rip + .Lm_addenv]
    lea rsi, [rip + .Lempty]
    call cd_menu_item
    lea rax, [rip + cd_rects]   # under +
    mov edi, [rax + 16*CP_ADD]
    mov esi, [rax + 16*CP_ADD + 4]
    add esi, [rax + 16*CP_ADD + 12]
    call cd_menu_show
    EPILOGUE

# ---------------- the menus ----------------

# cd_menu_begin(kind), cd_menu_item(label cstr, value cstr), cd_menu_show(x, y): a menu of values;
#   choosing one calls cd_menu_pick(i)
cd_menu_begin:
    mov [rip + cd_mkind], edi
    mov dword ptr [rip + cd_mn], 0
    lea rdi, [rip + cd_mtext]
    jmp sb_clear
cd_menu_item:
    PROLOGUE
    mov r12, rdi
    mov r13, rsi
    mov ebx, [rip + cd_mn]
    cmp ebx, CD_MENU_MAX
    jae 9f
    inc dword ptr [rip + cd_mn]
    mov rax, [rip + cd_mtext + SB_len]  # offsets now, pointers once the text stops growing
    lea rcx, [rip + cd_mitems]
    mov rdx, rbx
    shl rdx, 4
    mov [rcx + rdx], rax
    lea rdi, [rip + cd_mtext]
    mov rsi, r12
    call sb_push_cstr
    lea rdi, [rip + cd_mtext]
    xor esi, esi
    call sb_push_byte
    mov rax, [rip + cd_mtext + SB_len]
    lea rcx, [rip + cd_mvals]
    mov [rcx + rbx*8], rax
    lea rdi, [rip + cd_mtext]
    mov rsi, r13
    call sb_push_cstr
    lea rdi, [rip + cd_mtext]
    xor esi, esi
    call sb_push_byte
9:  EPILOGUE
cd_menu_show:
    PROLOGUE
    mov r12d, edi
    mov r13d, esi
    xor ebx, ebx
1:  cmp ebx, [rip + cd_mn]
    jae 2f
    lea rcx, [rip + cd_mitems]
    mov rdx, rbx
    shl rdx, 4
    mov rax, [rcx + rdx]
    add rax, [rip + cd_mtext + SB_ptr]
    mov [rcx + rdx], rax
    lea rax, [rip + cd_mpicks]
    mov rax, [rax + rbx*8]
    mov [rcx + rdx + 8], rax
    lea rcx, [rip + cd_mvals]
    mov rax, [rcx + rbx*8]
    add rax, [rip + cd_mtext + SB_ptr]
    mov [rcx + rbx*8], rax
    inc ebx
    jmp 1b
2:  lea rcx, [rip + cd_mitems]
    mov rdx, rbx
    shl rdx, 4
    mov qword ptr [rcx + rdx], 0
    mov qword ptr [rcx + rdx + 8], 0
    test ebx, ebx
    jz 9f
    lea rdi, [rip + cd_mitems]
    mov esi, r12d
    mov edx, r13d
    call ctx_menu_open
9:  EPILOGUE

# cd_menu_pick(i): the menu's choice applied
cd_menu_pick:
    PROLOGUE
    mov ebx, edi
    cmp ebx, [rip + cd_mn]
    jae 9f
    lea rax, [rip + cd_mvals]
    mov r12, [rax + rbx*8]      # its value
    mov eax, [rip + cd_mkind]
    mov dword ptr [rip + cd_mkind], 0
    cmp eax, 4
    jne 1f
    mov edi, ebx                # Run or Debug
    call cd_run
    jmp 9f
1:  cmp eax, 6                  # +: a template, a task, an input
    jne 10f
    cmp ebx, [rip + cd_ntpl]
    jb 13f
    jne 14f
    call cd_newtask
    jmp 9f
14: call cd_newenv
    jmp 9f
13: mov edi, ebx
    call dview_template
    test rdx, rdx
    jz 9f
    mov rdi, rax
    mov rsi, rdx
    call cdlg_add_template
    jmp 9f
10: cmp eax, 5
    jne 11f
    cmp byte ptr [r12], 1       # a step list's New task...
    jne 12f
    call cd_newtask_step
    jmp 9f
12: mov edi, [rip + cd_mfield]  # ... or a task added to it
    mov rsi, r12
    call cd_steps_add
    jmp 9f
11: mov r14d, eax
    call cd_apply
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    call cd_rec
    lea r13, [rax + SB_SIZE]
    cmp r14d, 1
    jne 2f
    mov rdi, r13                # the debugger
    lea rsi, [rip + .Lk_type]
    mov rdx, r12
    call kv_setc
    jmp 8f
2:  cmp r14d, 2
    jne 3f
    mov rdi, r13                # the mode
    lea rsi, [rip + .Lk_mode]
    mov rdx, r12
    call kv_setc
    jmp 8f
3:  cmp r14d, 3
    jne 9f
    # an option: "KEY\tDEFAULT"
    mov rcx, r12
31: cmp byte ptr [rcx], 9
    je 32f
    cmp byte ptr [rcx], 0
    je 9f
    inc rcx
    jmp 31b
32: mov byte ptr [rcx], 0
    lea rdx, [rcx + 1]
    mov rdi, r13
    mov rsi, r12
    call kv_setc
8:  mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
    cmp r14d, 3                 # an added option: the keys go to its field
    jne 9f
    mov eax, [rip + cd_nf]
    mov [rip + cd_focus], eax
9:  EPILOGUE

cd_mp0:
    mov edi, 0
    jmp cd_menu_pick
cd_mp1:
    mov edi, 1
    jmp cd_menu_pick
cd_mp2:
    mov edi, 2
    jmp cd_menu_pick
cd_mp3:
    mov edi, 3
    jmp cd_menu_pick
cd_mp4:
    mov edi, 4
    jmp cd_menu_pick
cd_mp5:
    mov edi, 5
    jmp cd_menu_pick
cd_mp6:
    mov edi, 6
    jmp cd_menu_pick
cd_mp7:
    mov edi, 7
    jmp cd_menu_pick
cd_mp8:
    mov edi, 8
    jmp cd_menu_pick
cd_mp9:
    mov edi, 9
    jmp cd_menu_pick
cd_mp10:
    mov edi, 10
    jmp cd_menu_pick
cd_mp11:
    mov edi, 11
    jmp cd_menu_pick
cd_mp12:
    mov edi, 12
    jmp cd_menu_pick
cd_mp13:
    mov edi, 13
    jmp cd_menu_pick
cd_mp14:
    mov edi, 14
    jmp cd_menu_pick
cd_mp15:
    mov edi, 15
    jmp cd_menu_pick
cd_mp16:
    mov edi, 16
    jmp cd_menu_pick
cd_mp17:
    mov edi, 17
    jmp cd_menu_pick
cd_mp18:
    mov edi, 18
    jmp cd_menu_pick
cd_mp19:
    mov edi, 19
    jmp cd_menu_pick
cd_mp20:
    mov edi, 20
    jmp cd_menu_pick
cd_mp21:
    mov edi, 21
    jmp cd_menu_pick
cd_mp22:
    mov edi, 22
    jmp cd_menu_pick
cd_mp23:
    mov edi, 23
    jmp cd_menu_pick
cd_mp24:
    mov edi, 24
    jmp cd_menu_pick
cd_mp25:
    mov edi, 25
    jmp cd_menu_pick
cd_mp26:
    mov edi, 26
    jmp cd_menu_pick
cd_mp27:
    mov edi, 27
    jmp cd_menu_pick
cd_mp28:
    mov edi, 28
    jmp cd_menu_pick
cd_mp29:
    mov edi, 29
    jmp cd_menu_pick
cd_mp30:
    mov edi, 30
    jmp cd_menu_pick
cd_mp31:
    mov edi, 31
    jmp cd_menu_pick
cd_mp32:
    mov edi, 32
    jmp cd_menu_pick
cd_mp33:
    mov edi, 33
    jmp cd_menu_pick
cd_mp34:
    mov edi, 34
    jmp cd_menu_pick
cd_mp35:
    mov edi, 35
    jmp cd_menu_pick
cd_mp36:
    mov edi, 36
    jmp cd_menu_pick
cd_mp37:
    mov edi, 37
    jmp cd_menu_pick
cd_mp38:
    mov edi, 38
    jmp cd_menu_pick
cd_mp39:
    mov edi, 39
    jmp cd_menu_pick
cd_mp40:
    mov edi, 40
    jmp cd_menu_pick
cd_mp41:
    mov edi, 41
    jmp cd_menu_pick
cd_mp42:
    mov edi, 42
    jmp cd_menu_pick
cd_mp43:
    mov edi, 43
    jmp cd_menu_pick
cd_mp44:
    mov edi, 44
    jmp cd_menu_pick
cd_mp45:
    mov edi, 45
    jmp cd_menu_pick
cd_mp46:
    mov edi, 46
    jmp cd_menu_pick
cd_mp47:
    mov edi, 47
    jmp cd_menu_pick

# cd_debugger_menu(x, y): the installed debuggers
cd_debugger_menu:
    PROLOGUE
    mov r12d, edi
    mov r13d, esi
    mov edi, 1
    call cd_menu_begin
    xor ebx, ebx
1:  cmp ebx, [rip + g_ndebuggers]
    jae 2f
    mov edi, ebx
    call dbg_live
    test eax, eax
    jz 11f
    mov edi, ebx
    call dbg_row
    mov rsi, [rax + DBG_type]
    mov rdi, [rax + DBG_title]
    test rdi, rdi
    jnz 12f
    mov rdi, rsi
12: call cd_menu_item
11: inc ebx
    jmp 1b
2:  mov edi, r12d
    mov esi, r13d
    call cd_menu_show
    EPILOGUE

# cd_mode_menu(x, y): the modes the debugger declares (attr.mode = choice ...)
cd_mode_menu:
    PROLOGUE 16
    mov [rsp], edi
    mov [rsp + 4], esi
    mov edi, [rip + cd_sel]
    call cd_dbg
    test eax, eax
    js 9f
    mov edi, eax
    lea rsi, [rip + .Lk_mode]
    mov edx, 4
    call dbg_attr
    test rax, rax
    jz 9f
    mov r12, rax
    lea r13, [rax + rdx]
    mov edi, 2
    call cd_menu_begin
    lea rdi, [rip + cd_tmp]     # the words after "choice"
    mov rsi, r12
    mov rdx, r13
    sub rdx, r12
    call cd_sbset
    lea rdi, [rip + cd_tmp]
    call cd_z
    mov r12, [rip + cd_tmp + SB_ptr]
    mov r13, r12
    add r13, [rip + cd_tmp + SB_len]
    xor ebx, ebx                # the word's index (0: "choice")
1:  cmp r12, r13
    jae 8f
    cmp byte ptr [r12], ' '
    jne 2f
    inc r12
    jmp 1b
2:  mov r14, r12
3:  cmp r14, r13
    jae 4f
    cmp byte ptr [r14], ' '
    je 4f
    inc r14
    jmp 3b
4:  mov byte ptr [r14], 0
    test ebx, ebx
    jz 5f
    mov rdi, r12
    mov rsi, r12
    call cd_menu_item
5:  inc ebx
    lea r12, [r14 + 1]
    jmp 1b
8:  mov edi, [rsp]
    mov esi, [rsp + 4]
    call cd_menu_show
9:  EPILOGUE

# cd_modify_menu(x, y): the options not set yet: Paths to .env files, Before launch, After the
#   session, then the keys the debugger declares that the form does not show on its own
cd_modify_menu:
    PROLOGUE 32
    mov [rsp], edi
    mov [rsp + 4], esi
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    call cd_rec
    lea r13, [rax + SB_SIZE]
    mov edi, 3
    call cd_menu_begin
    lea r12, [rip + base_opts]  # label, "key\tdefault"
1:  mov rsi, [r12 + 8]
    test rsi, rsi
    jz 2f
    mov rdi, [r12 + 16]         # the key alone
    call opt_set
    test eax, eax
    jnz 11f
    mov rdi, [r12]
    mov rsi, [r12 + 8]
    call cd_menu_item
11: add r12, 24
    jmp 1b
2:  mov edi, [rip + cd_sel]
    call cd_dbg
    test eax, eax
    js 8f
    mov edi, eax
    call dbg_row
    mov rax, [rax + DBG_attrs]
    test rax, rax
    jz 8f
    mov r14, [rax + SB_ptr]
    mov r15, r14
    add r15, [rax + SB_len]
3:  cmp r14, r15
    jae 8f
    mov rbx, r14                # NAME \t TYPE \n
31: cmp byte ptr [rbx], 9
    je 32f
    inc rbx
    jmp 31b
32: mov [rsp + 8], rbx
    mov rcx, rbx
33: cmp byte ptr [rcx], 10
    je 34f
    inc rcx
    jmp 33b
34: mov [rsp + 16], rcx
    mov rdi, r14
    mov rsi, rbx
    sub rsi, r14
    cmp rsi, CD_KEY_MAX - 8
    jae 39f
    call cd_std
    test eax, eax
    jnz 39f
    lea rdi, [rip + cd_tmp2]    # "key\tdefault": yes for a bool, a choice's first word, else empty
    mov rsi, r14
    mov rdx, rbx
    sub rdx, r14
    call cd_sbset
    lea rdi, [rip + cd_tmp2]
    call cd_z
    mov rdi, rax
    call opt_set
    test eax, eax
    jnz 39f
    lea rdi, [rip + cd_tmp2]
    mov esi, 9
    call sb_push_byte
    mov rdi, [rsp + 8]
    inc rdi
    mov rsi, [rsp + 16]
    sub rsi, rdi
    lea rdx, [rip + .Lw_bool]
    push rdi
    push rsi
    call str_eq_cstr
    pop rsi
    pop rdi
    test eax, eax
    jz 35f
    lea rdi, [rip + cd_tmp2]
    lea rsi, [rip + .Lw_yes]
    call sb_push_cstr
    jmp 37f
35: cmp rsi, 7                  # "choice A B": A
    jb 37f
    cmp dword ptr [rdi], 0x696f6863     # "choi"
    jne 37f
    lea rcx, [rdi + 7]
    mov rdx, rcx
36: cmp rdx, [rsp + 16]
    jae 361f
    cmp byte ptr [rdx], ' '
    je 361f
    inc rdx
    jmp 36b
361: sub rdx, rcx
    lea rdi, [rip + cd_tmp2]
    mov rsi, rcx
    call sb_push
37: lea rdi, [rip + cd_tmp2]
    call cd_z
    mov rsi, rax
    mov rcx, rax                # the label: the key itself (up to the tab)
    lea rdi, [rip + cd_tmp]
    push rsi
    push rsi
    call sb_clear
    pop rsi
    pop rsi
    mov rcx, rsi
38: cmp byte ptr [rcx], 9
    je 381f
    inc rcx
    jmp 38b
381: lea rdi, [rip + cd_tmp]
    mov rdx, rcx
    sub rdx, rsi
    push rsi
    push rsi
    call sb_push
    lea rdi, [rip + cd_tmp]
    call cd_z
    pop rsi
    pop rsi
    mov rdi, rax
    call cd_menu_item
39: mov rax, [rsp + 16]
    lea r14, [rax + 1]
    jmp 3b
8:  mov edi, [rsp]
    mov esi, [rsp + 4]
    call cd_menu_show
9:  EPILOGUE

# opt_set(key cstr) -> eax 1 when the selected configuration has that key
opt_set:
    PROLOGUE
    mov rbx, rdi
    mov edi, [rip + cd_sel]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    mov rsi, rbx
    call kv_get
    xor ecx, ecx
    test rax, rax
    setnz cl
    mov eax, ecx
    EPILOGUE

# cd_run_menu(x, y): Run or Debug
cd_run_menu:
    PROLOGUE
    mov r12d, edi
    mov r13d, esi
    mov edi, 4
    call cd_menu_begin
    lea rdi, [rip + .Lb_run]
    lea rsi, [rip + .Lempty]
    call cd_menu_item
    lea rdi, [rip + .Lb_debug]
    lea rsi, [rip + .Lempty]
    call cd_menu_item
    mov edi, r12d
    mov esi, r13d
    call cd_menu_show
    EPILOGUE

# cd_request(attach): Launch (the request key goes) or Attach
cd_request:
    PROLOGUE
    mov ebx, edi
    call cd_apply
    mov edi, [rip + cd_sel]
    test edi, edi
    js 9f
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + .Lk_request]
    test ebx, ebx
    jz 1f
    lea rdx, [rip + .Lw_attach]
    call kv_setc
    jmp 2f
1:  call kv_del
2:  mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
9:  EPILOGUE

# cd_option_off(k): field k's key goes
cd_option_off:
    PROLOGUE
    mov ebx, edi
    call cd_apply
    mov edi, [rip + cd_sel]
    call cd_rec
    lea r12, [rax + SB_SIZE]
    mov edi, ebx
    call cd_fkeyp
    mov rdi, r12
    mov rsi, rax
    call kv_del
    mov dword ptr [rip + cd_dirty], 1
    mov dword ptr [rip + cd_focus], 0
    call cd_rebuild
    call cd_layout
    EPILOGUE

# cd_toggle(k): field k (a bool) yes <-> no
cd_toggle:
    PROLOGUE
    mov ebx, edi
    call cd_apply
    mov edi, [rip + cd_sel]
    call cd_rec
    lea r12, [rax + SB_SIZE]
    mov edi, ebx
    call cd_fkeyp
    mov r13, rax
    mov rdi, r12
    mov rsi, r13
    lea rdx, [rip + .Lw_yes]
    call kv_is
    lea rdx, [rip + .Lw_yes]
    test eax, eax
    jz 1f
    lea rdx, [rip + .Lw_no]
1:  mov rdi, r12
    mov rsi, r13
    call kv_setc
    mov dword ptr [rip + cd_dirty], 1
    call cd_layout
    EPILOGUE

# ---------------- drawing ----------------

# cd_rect(part, x, y, w, h)
cd_rect:
    shl edi, 4
    lea rax, [rip + cd_rects]
    mov [rax + rdi], esi
    mov [rax + rdi + 4], edx
    mov [rax + rdi + 8], ecx
    mov [rax + rdi + 12], r8d
    ret

# cd_press(focus, x, y, w, h): a press there gives that part the keys
cd_press:
    test dword ptr [rip + g_pressed], (1 << BTN_LEFT) | (1 << BTN_RIGHT)
    jz 9f
    push rdi
    mov edi, esi
    mov esi, edx
    mov edx, ecx
    mov ecx, r8d
    call ui_in
    pop rdi
    test eax, eax
    jz 9f
    mov [rip + cd_focus], edi
9:  ret

# cd_ibtn(part, x, y, size, icon, tip cstr) -> eax 1 when clicked: an icon button with its tooltip
cd_ibtn:
    PROLOGUE 16
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14d, ecx
    mov [rsp], r8d
    mov r15, r9
    mov edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov ecx, r14d
    mov r8d, r14d
    call cd_rect
    lea edi, [rbx + ID_CD]
    mov esi, r12d
    mov edx, r13d
    mov ecx, r14d
    mov r8d, r14d
    mov r9d, [rsp]
    call ui_icon_btn
    mov [rsp + 4], eax
    lea edi, [rbx + ID_CD]
    mov esi, r12d
    lea edx, [r13 + r14]
    mov ecx, r14d
    mov r8d, eax
    mov r9, r15
    call tip_note_text
    xor eax, eax
    test dword ptr [rsp + 4], UB_CLICK
    setnz al
    EPILOGUE

# cd_btn(part, x, y, label cstr, primary) -> eax 1 when clicked, edx its width: a text button
cd_btn:
    PROLOGUE 32
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14, rcx
    mov [rsp], r8d
    mov rdi, r14
    call strlen
    lea rdi, [rip + g_face_ui]
    mov rsi, r14
    mov rdx, rax
    call text_width
    M ecx, MI_24
    add eax, ecx
    mov r15d, eax               # its width
    mov edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov ecx, r15d
    M r8d, MI_28
    call cd_rect
    lea edi, [rbx + ID_CD]
    mov esi, r12d
    mov edx, r13d
    mov ecx, r15d
    M r8d, MI_28
    call ui_btn
    mov [rsp + 4], eax
    COLOR r9d, T_INPUT
    COLOR eax, T_BORDER
    cmp dword ptr [rsp], 0
    je 1f
    COLOR r9d, T_ACCENT
    COLOR eax, T_ACCENT
1:  test dword ptr [rsp + 4], UB_HOVER
    jz 2f
    cmp dword ptr [rsp], 0
    jne 2f
    COLOR r9d, T_HOVER
2:  push r9
    push r9
    mov edi, r12d
    mov esi, r13d
    mov edx, r15d
    M ecx, MI_28
    M r8d, MI_RADIUS
    mov r9d, eax
    call gfx_frame
    add rsp, 16
    COLOR eax, T_FG
    cmp dword ptr [rsp], 0
    je 3f
    COLOR eax, T_ACCENT_FG
3:  push rax
    push rax
    lea rdi, [rip + g_face_ui]
    mov esi, r12d
    mov edx, r13d
    mov ecx, r15d
    M r8d, MI_28
    mov r9, r14
    call ui_text_center
    add rsp, 16
    xor eax, eax
    test dword ptr [rsp + 4], UB_CLICK
    setnz al
    mov edx, r15d
    EPILOGUE

# cdlg_draw(): the card over a dimmed window
FN cdlg_draw
    PROLOGUE 112
    cmp dword ptr [rip + cd_open], 0
    je 99f
    call palette_is_open        # the templates over it, or one of its menus: it takes no input
    mov [rsp + 104], eax
    call explorer_menu_open
    or [rsp + 104], eax
    cmp dword ptr [rsp + 104], 0
    je 1f
    mov dword ptr [rip + g_block], 1
1:  xor edi, edi
    xor esi, esi
    mov edx, [rip + g_cv + CV_w]
    mov ecx, [rip + g_cv + CV_h]
    mov r8d, 0x40000000
    call gfx_fill
    mov edi, 1000               # the card: 1000 x 640 points, inside the window
    call sc
    mov ecx, [rip + g_cv + CV_w]
    sub ecx, [rip + g_mt + 4*MI_48]
    cmp eax, ecx
    cmovg eax, ecx
    mov [rsp + 8], eax          # w
    mov edi, 640
    call sc
    mov ecx, [rip + g_cv + CV_h]
    sub ecx, [rip + g_mt + 4*MI_48]
    cmp eax, ecx
    cmovg eax, ecx
    mov [rsp + 12], eax         # h
    mov eax, [rip + g_cv + CV_w]
    sub eax, [rsp + 8]
    sar eax, 1
    mov [rsp], eax              # x
    mov eax, [rip + g_cv + CV_h]
    sub eax, [rsp + 12]
    sar eax, 1
    mov [rsp + 4], eax          # y
    mov edi, [rsp]
    mov esi, [rsp + 4]
    mov edx, [rsp + 8]
    mov ecx, [rsp + 12]
    call ui_card
    M eax, MI_16
    mov [rsp + 16], eax         # the padding
    M eax, MI_40
    mov [rsp + 20], eax         # the title row
    lea rdi, [rip + g_face_ui]
    mov esi, [rsp]
    add esi, [rsp + 16]
    mov edx, [rsp + 4]
    mov ecx, [rsp + 20]
    lea r8, [rip + .Ltitle]
    COLOR r9d, T_FG
    call ui_text_c
    M ecx, MI_24                # the x: Cancel
    mov esi, [rsp]
    add esi, [rsp + 8]
    sub esi, [rsp + 16]
    sub esi, ecx
    mov edx, [rsp + 20]
    sub edx, ecx
    sar edx, 1
    add edx, [rsp + 4]
    mov edi, CP_CLOSE
    mov r8d, IC_CLOSE
    lea r9, [rip + .Lt_cancel]
    call cd_ibtn
    test eax, eax
    jz 2f
    call cd_close
    jmp 98f
2:  # the footer: where it is saved, Run, Cancel, Apply, OK (from the right)
    M eax, MI_48
    mov [rsp + 24], eax         # its height
    mov eax, [rsp + 4]
    add eax, [rsp + 12]
    sub eax, [rsp + 24]
    M ecx, MI_28
    mov edx, [rsp + 24]
    sub edx, ecx
    sar edx, 1
    add eax, edx
    mov [rsp + 28], eax         # the buttons' y
    mov eax, [rsp]
    add eax, [rsp + 8]
    sub eax, [rsp + 16]
    mov [rsp + 32], eax         # the next button's right edge
    lea rdi, [rip + .Lb_ok]
    mov esi, 1
    call cd_footbtn
    test eax, eax
    jz 21f
    call cd_ok
    jmp 98f
21: lea rdi, [rip + .Lb_apply]
    xor esi, esi
    call cd_footbtn
    test eax, eax
    jz 22f
    call cd_applybtn
22: lea rdi, [rip + .Lb_cancel]
    xor esi, esi
    call cd_footbtn
    test eax, eax
    jz 23f
    call cd_close
    jmp 98f
23: M ecx, MI_28                # Run's chevron, then Run
    mov esi, [rsp + 32]
    sub esi, [rip + g_mt + 4*MI_8]
    sub esi, ecx
    mov [rsp + 32], esi
    mov edi, CP_RUNMORE
    mov edx, [rsp + 28]
    mov r8d, IC_CHEV_D
    lea r9, [rip + .Lt_runas]
    call cd_ibtn
    test eax, eax
    jz 24f
    mov edi, [rsp + 32]
    mov esi, [rsp + 28]
    call cd_run_menu
24: lea rdi, [rip + .Lb_run]
    xor esi, esi
    call cd_footbtn_tight
    test eax, eax
    jz 25f
    xor edi, edi
    call cd_run
    jmp 98f
25: # at the left: where it is saved, Open file, a write failure, unsaved changes
    lea rdi, [rip + g_face_small]
    mov esi, [rsp]
    add esi, [rsp + 16]
    mov edx, [rsp + 28]
    M ecx, MI_28
    lea r8, [rip + .Lsaved]
    COLOR r9d, T_MUTED
    call ui_text_c
    mov [rsp + 36], eax
    lea rdi, [rip + .Lopen]
    call strlen
    lea rdi, [rip + g_face_small]
    lea rsi, [rip + .Lopen]
    mov rdx, rax
    call text_width
    mov r12d, eax
    mov edi, CP_OPEN
    mov esi, [rsp + 36]
    mov edx, [rsp + 28]
    mov ecx, r12d
    M r8d, MI_28
    call cd_rect
    mov edi, ID_CD + CP_OPEN
    mov esi, [rsp + 36]
    mov edx, [rsp + 28]
    mov ecx, r12d
    M r8d, MI_28
    call ui_btn
    mov [rsp + 40], eax
    lea rdi, [rip + g_face_small]
    mov esi, [rsp + 36]
    mov edx, [rsp + 28]
    M ecx, MI_28
    lea r8, [rip + .Lopen]
    COLOR r9d, T_ACCENT
    call ui_text_c
    mov [rsp + 36], eax
    test dword ptr [rsp + 40], UB_CLICK
    jz 26f
    call cd_openfile
    jmp 98f
26: lea r8, [rip + .Lunsaved]
    COLOR r9d, T_WARNING
    cmp dword ptr [rip + cd_err], 0
    je 261f
    lea r8, [rip + .Lunwritten]
    COLOR r9d, T_ERROR
    jmp 262f
261: cmp dword ptr [rip + cd_dirty], 0
    je 27f
262: lea rdi, [rip + g_face_small]
    mov esi, [rsp + 36]
    add esi, [rip + g_mt + 4*MI_8]
    mov edx, [rsp + 28]
    M ecx, MI_28
    call ui_text_c
27: # the body: the list at the left, the form at the right
    mov eax, [rsp + 4]
    add eax, [rsp + 20]
    mov [rsp + 44], eax         # its top
    mov ecx, [rsp + 4]
    add ecx, [rsp + 12]
    sub ecx, [rsp + 24]
    sub ecx, eax
    mov [rsp + 48], ecx         # its height
    mov edi, 270
    call sc
    mov [rsp + 52], eax         # the list's width
    # the list's buttons
    M eax, MI_28
    mov [rsp + 56], eax
    mov eax, [rsp]
    add eax, [rsp + 16]
    mov [rsp + 60], eax         # x as they go right
    lea r12, [rip + list_btns]
3:  mov edi, [r12]
    test edi, edi
    jz 4f
    mov esi, [rsp + 60]
    mov edx, [rsp + 44]
    mov ecx, [rsp + 56]
    mov r8d, [r12 + 4]
    mov r9, [r12 + 8]
    call cd_ibtn
    test eax, eax
    jz 31f
    call [r12 + 16]
    jmp 98f
31: mov eax, [rsp + 60]
    add eax, [rsp + 56]
    add eax, [rip + g_mt + 4*MI_2]
    mov [rsp + 60], eax
    add r12, 24
    jmp 3b
4:  # the list, framed
    mov eax, [rsp + 44]
    add eax, [rsp + 56]
    add eax, [rip + g_mt + 4*MI_4]
    mov [rsp + 64], eax         # its top
    mov ecx, [rsp + 44]
    add ecx, [rsp + 48]
    sub ecx, eax
    mov [rsp + 68], ecx         # its height
    mov edx, [rsp + 52]
    sub edx, [rsp + 16]
    mov [rsp + 72], edx         # its width
    mov edi, [rsp]
    add edi, [rsp + 16]
    mov esi, eax
    M r8d, MI_RADIUS
    COLOR r9d, T_BORDER
    COLOR eax, T_INPUT
    push rax
    push rax
    call gfx_frame
    add rsp, 16
    xor edi, edi
    mov esi, [rsp]
    add esi, [rsp + 16]
    mov edx, [rsp + 64]
    mov ecx, [rsp + 72]
    mov r8d, [rsp + 68]
    call cd_press
    mov edi, CP_TREE
    mov esi, [rsp]
    add esi, [rsp + 16]
    mov edx, [rsp + 64]
    mov ecx, [rsp + 72]
    mov r8d, [rsp + 68]
    call cd_rect
    M eax, MI_2
    mov rdi, [rip + cd_tree]
    mov esi, [rsp]
    add esi, [rsp + 16]
    add esi, eax
    mov edx, [rsp + 64]
    add edx, eax
    mov ecx, [rsp + 72]
    sub ecx, eax
    sub ecx, eax
    mov r8d, [rsp + 68]
    sub r8d, eax
    sub r8d, eax
    xor r9d, r9d
    cmp dword ptr [rip + cd_focus], 0
    sete r9b
    call tree_draw
    # the form
    mov edi, [rsp]
    add edi, [rsp + 52]
    add edi, [rsp + 16]
    mov esi, [rsp + 44]
    mov edx, [rsp + 8]
    sub edx, [rsp + 52]
    sub edx, [rsp + 16]
    sub edx, [rsp + 16]
    mov ecx, [rsp + 48]
    call cd_form
    cmp dword ptr [rip + cd_wantadd], 0
    je 98f
    mov dword ptr [rip + cd_wantadd], 0
    call cd_add
98: cmp dword ptr [rsp + 104], 0
    je 99f
    mov dword ptr [rip + g_block], 0
99: EPILOGUE

# cd_footbtn(label, primary) -> eax 1 when clicked: a footer button left of [rsp + 32] in cdlg_draw's
#   frame (its parts by label: OK, Apply, Cancel, Run)
cd_footbtn:
    mov edx, 1
    jmp cd_footbtn_x
cd_footbtn_tight:
    xor edx, edx
cd_footbtn_x:
    PROLOGUE 16
    mov r12, rdi
    mov r13d, esi
    mov [rsp], edx
    mov rdi, r12
    call strlen
    lea rdi, [rip + g_face_ui]
    mov rsi, r12
    mov rdx, rax
    call text_width
    M ecx, MI_24
    add eax, ecx
    mov ecx, [rbp + 16 + 32]    # cdlg_draw's [rsp + 32] (its frame: rbp + 16 is its rsp)
    sub ecx, eax
    cmp dword ptr [rsp], 0
    je 1f
    sub ecx, [rip + g_mt + 4*MI_8]
1:  mov [rbp + 16 + 32], ecx
    mov edi, CP_OK              # the part by label
    lea rax, [rip + .Lb_ok]
    cmp r12, rax
    je 2f
    mov edi, CP_APPLY
    lea rax, [rip + .Lb_apply]
    cmp r12, rax
    je 2f
    mov edi, CP_CANCEL
    lea rax, [rip + .Lb_cancel]
    cmp r12, rax
    je 2f
    mov edi, CP_RUN
2:  mov esi, ecx
    mov edx, [rbp + 16 + 28]
    mov rcx, r12
    mov r8d, r13d
    call cd_btn
    EPILOGUE

# cd_form(x, y, w, h): the selected configuration's form
cd_form:
    PROLOGUE 64
    mov [rsp], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], ecx
    mov edi, [rip + cd_sel]
    test edi, edi
    jns 1f
    lea rdi, [rip + g_face_small]       # nothing yet
    mov esi, [rsp]
    mov edx, [rsp + 4]
    mov ecx, [rsp + 8]
    mov r8d, [rsp + 12]
    lea r9, [rip + .Lnone]
    COLOR eax, T_MUTED
    push rax
    push rax
    call ui_text_center
    add rsp, 16
    jmp 9f
1:  mov edi, [rsp]
    mov esi, [rsp + 4]
    mov edx, [rsp + 8]
    mov ecx, [rsp + 12]
    call gfx_clip_push
    mov edi, [rsp]              # the wheel scrolls it (within what it holds)
    mov esi, [rsp + 4]
    mov edx, [rsp + 8]
    mov ecx, [rsp + 12]
    call ui_in
    test eax, eax
    jz 01f
    mov eax, [rip + g_scroll_y]
    add [rip + cd_fscroll], eax
01: mov eax, [rip + cd_fheight]
    sub eax, [rsp + 12]
    jns 02f
    xor eax, eax
02: cmp [rip + cd_fscroll], eax
    jle 03f
    mov [rip + cd_fscroll], eax
03: cmp dword ptr [rip + cd_fscroll], 0
    jge 04f
    mov dword ptr [rip + cd_fscroll], 0
04: mov r12d, [rsp + 4]         # y as it goes down
    sub r12d, [rip + cd_fscroll]
    M eax, MI_32
    mov [rsp + 16], eax         # a row
    mov edi, 190
    call sc
    mov [rsp + 20], eax         # the labels' column
    # Name
    xor edi, edi
    mov esi, r12d
    call cd_row
    add r12d, [rsp + 16]
    add r12d, [rip + g_mt + 4*MI_8]
    # a task: Shell, Node or Python
    mov edi, [rip + cd_sel]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + .Lk_task]
    call kv_get
    test rax, rax
    jz 101f
    mov edi, [rsp]
    mov esi, r12d
    lea rdx, [rip + task_choice]
    call cd_choice
    test eax, eax
    jnz 91f
    jmp 16f
101: mov edi, [rip + cd_sel]    # an environment: Set as active (or Active, a click turns it off)
    call cd_env_is_active
    cmp eax, 0
    jl 10f
    mov [rsp + 32], eax
    mov edi, CP_ACTIVE
    mov esi, [rsp]
    mov edx, r12d
    lea rcx, [rip + .Lb_setactive]
    test eax, eax
    jz 102f
    lea rcx, [rip + .Lb_active]
102: mov r8d, eax
    call cd_btn
    test eax, eax
    jz 103f
    call cd_apply
    xor esi, esi                # Active: none
    cmp dword ptr [rsp + 32], 0
    jne 104f
    mov edi, [rip + cd_sel]
    call cd_rec
    mov rdi, [rax + SB_ptr]
    add rdi, 5
    mov rsi, [rax + SB_len]
    sub rsi, 5
104: call dcfg_env_set
    call cd_rebuild
    jmp 91f
103: lea rdi, [rip + g_face_small]   # what it does, after the button
    mov esi, [rsp]
    add esi, edx
    add esi, [rip + g_mt + 4*MI_12]
    mov edx, r12d
    M ecx, MI_28
    lea r8, [rip + .Lh_active]
    COLOR r9d, T_MUTED
    call ui_text_c
    jmp 16f
10: # the debugger, Launch or Attach, the mode; Modify options at the right
    mov edi, [rip + cd_sel]
    lea rsi, [rip + cd_tmp]
    call cd_type
    mov rdi, [rip + cd_tmp + SB_ptr]
    mov rsi, [rip + cd_tmp + SB_len]
    call type_title
    mov rcx, rax
    mov edi, CP_DEBUGGER
    mov esi, [rsp]
    mov edx, r12d
    call cd_menubtn
    mov [rsp + 24], eax         # its right edge
    test edx, edx
    jz 11f
    mov edi, [rsp]
    mov esi, r12d
    call cd_debugger_menu
11: lea rdi, [rip + .Lk_compound]       # a compound: no request or mode
    call opt_set
    test eax, eax
    jnz 15f
    mov edi, CP_LAUNCH
    mov esi, [rsp + 24]
    add esi, [rip + g_mt + 4*MI_12]
    mov edx, r12d
    lea rcx, [rip + .Lb_launch]
    xor r8d, r8d
    cmp dword ptr [rip + cd_attach], 0
    sete r8b
    call cd_btn
    test eax, eax
    jz 12f
    xor edi, edi
    call cd_request
    jmp 91f
12: mov eax, [rsp + 24]
    add eax, [rip + g_mt + 4*MI_12]
    add eax, edx
    add eax, [rip + g_mt + 4*MI_4]
    mov [rsp + 24], eax
    mov edi, CP_ATTACH
    mov esi, eax
    mov edx, r12d
    lea rcx, [rip + .Lb_attach]
    mov r8d, [rip + cd_attach]
    call cd_btn
    test eax, eax
    jz 13f
    mov edi, 1
    call cd_request
    jmp 91f
13: add [rsp + 24], edx
    mov edi, [rip + cd_sel]     # the mode, when the debugger declares modes
    call cd_dbg
    test eax, eax
    js 15f
    mov edi, eax
    lea rsi, [rip + .Lk_mode]
    mov edx, 4
    call dbg_attr
    test rax, rax
    jz 15f
    mov edi, [rip + cd_sel]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + .Lk_mode]
    call kv_get
    lea rdi, [rip + cd_title]
    push rax
    push rdx
    call sb_clear
    lea rdi, [rip + cd_title]
    lea rsi, [rip + .Ll_mode]
    call sb_push_cstr
    pop rdx
    pop rsi
    test rsi, rsi
    jnz 14f
    lea rsi, [rip + .Ll_default]
    mov rdi, rsi
    push rsi
    push rsi
    call strlen
    pop rsi
    pop rsi
    mov rdx, rax
14: lea rdi, [rip + cd_title]
    call sb_push
    lea rdi, [rip + cd_title]
    call cd_z
    mov rcx, rax
    mov edi, CP_MODE
    mov esi, [rsp + 24]
    add esi, [rip + g_mt + 4*MI_12]
    mov edx, r12d
    call cd_menubtn
    test edx, edx
    jz 15f
    mov edi, [rsp + 24]
    add edi, [rip + g_mt + 4*MI_12]
    mov esi, r12d
    call cd_mode_menu
15:
16: add r12d, [rsp + 16]
    add r12d, [rip + g_mt + 4*MI_12]
    mov edi, [rsp]              # a line under the head
    mov esi, r12d
    mov edx, [rsp + 8]
    M ecx, MI_1
    COLOR r8d, T_BORDER
    call gfx_fill
    add r12d, [rip + g_mt + 4*MI_12]
    # the fields
    mov ebx, 1
2:  cmp ebx, [rip + cd_nf]
    jae 90f
    lea eax, [rbx + 1]          # the field the keys just went to: in view
    cmp eax, [rip + cd_focus]
    jne 22f
    cmp eax, [rip + cd_lastfocus]
    je 22f
    mov [rip + cd_lastfocus], eax
    mov eax, r12d
    sub eax, [rsp + 4]
    js 23f                      # above the view
    add eax, [rsp + 16]
    sub eax, [rsp + 12]
    jle 22f
    add [rip + cd_fscroll], eax # below it
    mov dword ptr [rip + g_dirty], 1
    jmp 22f
23: add [rip + cd_fscroll], eax
    mov dword ptr [rip + g_dirty], 1
22: mov edi, ebx
    mov esi, r12d
    call cd_row
    test eax, eax
    jnz 91f                     # an x took the field away: drawn again next frame
    add r12d, [rsp + 16]
    add r12d, [rip + cd_rowextra]
    lea rax, [rip + cd_fhint]   # its help line, under the field
    mov r8, [rax + rbx*8]
    test r8, r8
    jz 21f
    lea rdi, [rip + g_face_small]
    mov esi, [rsp]
    add esi, [rsp + 20]
    mov edx, r12d
    M ecx, MI_24
    COLOR r9d, T_MUTED
    call ui_text_c
    add r12d, [rip + g_mt + 4*MI_24]
21: add r12d, [rip + g_mt + 4*MI_6]
    inc ebx
    jmp 2b
90: sub r12d, [rsp + 4]         # all it holds
    add r12d, [rip + cd_fscroll]
    add r12d, [rip + g_mt + 4*MI_12]
    mov [rip + cd_fheight], r12d
91: call gfx_clip_pop
9:  EPILOGUE

# cd_row(k, y) -> eax 1 when its x was clicked: field k's label, its field (or checkbox) and, for an
#   option, its x; in cd_form's frame ([rbp + 16] is cd_form's rsp)
cd_row:
    PROLOGUE 32
    mov ebx, edi
    mov r12d, esi
    lea r15, [rbp + 16]         # cd_form's locals (its rsp when it called)
    mov eax, [r15]              # x
    mov [rsp], eax
    mov eax, [r15 + 8]          # w
    mov [rsp + 4], eax
    mov eax, [r15 + 16]         # row height
    mov [rsp + 8], eax
    mov eax, [r15 + 20]         # the labels' column
    mov [rsp + 12], eax
    lea rax, [rip + cd_fkind]
    mov r13d, [rax + rbx*4]
    lea rax, [rip + cd_fopt]
    mov r14d, [rax + rbx*4]
    mov dword ptr [rip + cd_rowextra], 0
    # the label
    lea rax, [rip + cd_flab]
    mov r8, [rax + rbx*8]
    test r8, r8
    jnz 1f
    mov edi, ebx
    call cd_fkeyp
    mov r8, rax
1:  cmp r13d, CK_BOOL           # a bool: a checkbox with the label after it
    je 5f
    lea rdi, [rip + g_face_ui]
    mov esi, [rsp]
    mov edx, r12d
    mov ecx, [rsp + 8]
    COLOR r9d, T_FG
    call ui_text_c
    cmp r13d, CK_VARS           # a variables table: Name, Value, x a row, and Add variable
    jne 10f
    mov edi, ebx
    mov esi, [rsp]
    add esi, [rsp + 12]
    mov edx, r12d
    mov ecx, [rsp + 4]
    sub ecx, [rsp + 12]
    mov r8d, [rsp + 8]
    call cd_vars
    jmp 9f
10: cmp r13d, CK_STEPS          # a step list: its tasks, one a row, and Add task
    jne 11f
    mov edi, ebx
    mov esi, [rsp]
    add esi, [rsp + 12]
    mov edx, r12d
    mov ecx, [rsp + 4]
    sub ecx, [rsp + 12]
    mov r8d, [rsp + 8]
    call cd_steps
    jmp 9f
11: # the field: from the column to the right edge (less the x of an option)
    mov eax, [rsp + 4]
    sub eax, [rsp + 12]
    test r14d, r14d
    jz 2f
    M ecx, MI_32
    sub eax, ecx
2:  mov [rsp + 16], eax         # its width
    mov eax, [rsp]
    add eax, [rsp + 12]
    mov [rsp + 20], eax         # its x
    lea edi, [rbx + 1]
    mov esi, eax
    mov edx, r12d
    mov ecx, [rsp + 16]
    mov r8d, [rsp + 8]
    call cd_press
    lea edi, [rbx + CP_FIELD]
    mov esi, [rsp + 20]
    mov edx, r12d
    mov ecx, [rsp + 16]
    mov r8d, [rsp + 8]
    call cd_rect
    mov edi, ebx
    call cd_tfp
    mov rdi, rax
    mov esi, [rsp + 20]
    mov edx, r12d
    mov ecx, [rsp + 16]
    mov r8d, [rsp + 8]
    lea eax, [rbx + 1]
    xor r9d, r9d
    cmp eax, [rip + cd_focus]
    sete r9b
    lea rax, [rip + cd_fph]
    mov rax, [rax + rbx*8]
    test rax, rax
    jnz 3f
    lea rax, [rip + .Lph_text]
    cmp r13d, CK_ENV
    jne 3f
    lea rax, [rip + .Lph_env]
3:  push rax
    push rax
    call ui_textfield
    add rsp, 16
    jmp 7f
5:  mov [rsp + 24], r8          # the checkbox: on when the value is yes
    lea edi, [rbx + CP_FIELD]
    mov esi, [rsp]
    mov edx, r12d
    mov ecx, [rsp + 4]
    M eax, MI_32
    sub ecx, eax
    mov r8d, [rsp + 8]
    call cd_rect
    lea edi, [rbx + ID_CD_FIELD]
    mov esi, [rsp]
    mov edx, r12d
    mov ecx, [rsp + 4]
    M eax, MI_32
    sub ecx, eax
    mov r8d, [rsp + 8]
    call ui_btn
    mov [rsp + 16], eax         # (the label is at [rsp + 24]: 8 bytes)
    mov edi, [rip + cd_sel]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    push rdi
    push rdi
    mov edi, ebx
    call cd_fkeyp
    pop rdi
    pop rdi
    mov rsi, rax
    lea rdx, [rip + .Lw_yes]
    call kv_is
    mov edi, [rsp]
    mov esi, r12d
    mov edx, eax
    mov rcx, [rsp + 24]
    call cd_checkbox
    test dword ptr [rsp + 16], UB_CLICK
    jz 7f
    mov edi, ebx
    call cd_toggle
    jmp 7f
7:  xor eax, eax
    test r14d, r14d             # an option's x
    jz 9f
    M ecx, MI_24
    mov esi, [rsp]
    add esi, [rsp + 4]
    sub esi, ecx
    mov edx, [rsp + 8]
    sub edx, ecx
    sar edx, 1
    add edx, r12d
    lea edi, [rbx + CP_FX]
    mov r8d, IC_CLOSE
    lea r9, [rip + .Lt_remove_opt]
    call cd_ibtn
    test eax, eax
    jz 9f
    mov edi, ebx
    call cd_option_off
    mov eax, 1
9:  EPILOGUE

# ---------------- tasks ----------------

# cd_taskkind(lines) -> eax 0 shell, 1 node, 2 python (task = ...; shell when it is something else)
cd_taskkind:
    PROLOGUE
    mov rbx, rdi
    mov rdi, rbx
    lea rsi, [rip + .Lk_task]
    lea rdx, [rip + .Lw_node]
    call kv_is
    test eax, eax
    jz 1f
    mov eax, 1
    EPILOGUE
1:  mov rdi, rbx
    lea rsi, [rip + .Lk_task]
    lea rdx, [rip + .Lw_python]
    call kv_is
    test eax, eax
    jz 9f
    mov eax, 2
9:  EPILOGUE

# cd_choice(x, y, choice) -> eax 1 when one was chosen, edx the right edge: a row of buttons for one
#   key's words (task_choice ...), the one the section has primary (else the first)
cd_choice:
    PROLOGUE 32
    mov r12d, edi
    mov r13d, esi
    mov r14, rdx
    mov edi, [rip + cd_sel]
    call cd_rec
    lea r15, [rax + SB_SIZE]
    mov dword ptr [rsp], 0      # the current one
    mov ebx, 1
1:  cmp ebx, [r14 + 8]
    jae 2f
    mov rdi, r15
    mov rsi, [r14]
    mov rdx, [r14 + 16 + rbx*8]
    call kv_is
    test eax, eax
    jz 11f
    mov [rsp], ebx
11: inc ebx
    jmp 1b
2:  xor ebx, ebx
3:  cmp ebx, [r14 + 8]
    jae 8f
    mov edi, [r14 + 12]
    add edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov eax, [r14 + 8]
    add eax, ebx
    mov rcx, [r14 + 16 + rax*8]
    xor r8d, r8d
    cmp ebx, [rsp]
    sete r8b
    call cd_btn
    test eax, eax
    jnz 4f
    add r12d, edx
    add r12d, [rip + g_mt + 4*MI_4]
    inc ebx
    jmp 3b
4:  call cd_apply
    mov edi, [rip + cd_sel]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    mov rsi, [r14]
    mov rdx, [r14 + 16 + rbx*8]
    call kv_setc
    mov dword ptr [rip + cd_dirty], 1
    call cd_rebuild
    call cd_layout
    mov eax, 1
    mov edx, r12d
    EPILOGUE
8:  xor eax, eax
    mov edx, r12d
    EPILOGUE

# cd_newenv(): an environment added (its variables to be written)
cd_newenv:
    PROLOGUE
    lea rdi, [rip + .Ltpl_env]
    call strlen
    lea rdi, [rip + .Ltpl_env]
    mov rsi, rax
    call cdlg_add_template
    EPILOGUE

# ---------------- environments ----------------

# cd_isenv(i) -> eax 1 for an environment ([env: NAME])
cd_isenv:
    PROLOGUE
    call cd_rec
    mov rdi, [rax + SB_ptr]
    xor ecx, ecx
    cmp qword ptr [rax + SB_len], 5
    jb 9f
    cmp dword ptr [rdi], 0x3a766e65     # "env:"
    jne 9f
    cmp byte ptr [rdi + 4], ' '
    jne 9f
    mov ecx, 1
9:  mov eax, ecx
    EPILOGUE

# cd_env_is_active(i) -> eax 1 the active environment, 0 another one, -1 not an environment
cd_env_is_active:
    PROLOGUE
    mov ebx, edi
    call cd_isenv
    test eax, eax
    jz 8f
    call dcfg_env_active
    mov r12, rax
    mov rdi, rax
    call strlen
    mov r13, rax
    mov edi, ebx
    call cd_rec
    mov rdi, [rax + SB_ptr]
    add rdi, 5
    mov rsi, [rax + SB_len]
    sub rsi, 5
    mov rdx, r12
    mov rcx, r13
    call str_eq
    EPILOGUE
8:  mov eax, -1
    EPILOGUE

# ---------------- a variables table ----------------

# cd_vtfp(cell) -> rax its TF (row * 2 + 0 name, 1 value)
cd_vtfp:
    imul rax, rdi, TF_SIZE
    lea rcx, [rip + cd_vtf]
    add rax, rcx
    ret

# cd_vars_load(lines): the rows from env.NAME = VALUE lines (cd_vmode 0), else every NAME = VALUE line
cd_vars_load:
    PROLOGUE 16
    mov rbx, rdi
    mov dword ptr [rip + cd_nvars], 0
    xor r12d, r12d              # the line's start
1:  cmp r12, [rbx + SB_len]
    jae 9f
    mov r13, r12
2:  cmp r13, [rbx + SB_len]
    jae 3f
    mov rax, [rbx + SB_ptr]
    cmp byte ptr [rax + r13], 10
    je 3f
    inc r13
    jmp 2b
3:  mov rdi, [rbx + SB_ptr]
    lea rsi, [rdi + r13]
    add rdi, r12
    call kv_line
    test rax, rax
    jz 8f
    cmp dword ptr [rip + cd_vmode], 0
    jne 4f
    cmp rdx, 5                  # env.NAME: NAME
    jb 8f
    cmp dword ptr [rax], 0x2e766e65
    jne 8f
    add rax, 4
    sub rdx, 4
4:  mov [rsp], rcx
    mov [rsp + 8], r8
    mov r14d, [rip + cd_nvars]
    cmp r14d, CD_VARS_MAX
    jae 9f
    inc dword ptr [rip + cd_nvars]
    push rax
    push rdx
    lea edi, [r14 * 2]
    call cd_vtfp
    mov rdi, rax
    pop rdx
    pop rsi
    call tf_set
    lea edi, [r14 * 2 + 1]
    call cd_vtfp
    mov rdi, rax
    mov rsi, [rsp]
    mov rdx, [rsp + 8]
    call tf_set
8:  lea r12, [r13 + 1]
    jmp 1b
9:  call cd_vars_ids
    EPILOGUE

# cd_vars_ids(): each cell's id, shown from its start
cd_vars_ids:
    PROLOGUE
    xor ebx, ebx
1:  cmp ebx, 2 * CD_VARS_MAX
    jae 9f
    mov edi, ebx
    call cd_vtfp
    lea ecx, [rbx + ID_CD_VAR]
    mov [rax + TF_id], ecx
    inc ebx
    jmp 1b
9:  EPILOGUE

# cd_vars_apply(lines): the rows written back (a row without a name is left out): env.NAME lines, or
#   an environment's lines (all of them)
cd_vars_apply:
    PROLOGUE
    mov r12, rdi
    lea rdi, [rip + cd_snew]
    call sb_clear
    xor ebx, ebx
1:  cmp ebx, [rip + cd_nvars]
    jae 5f
    lea edi, [rbx * 2]
    call cd_vtfp
    mov rdi, rax
    call tf_text
    test rdx, rdx
    jz 4f
    mov r13, rax
    mov r14, rdx
    cmp dword ptr [rip + cd_vmode], 0
    jne 2f
    cmp qword ptr [rip + cd_snew + SB_len], 0   # a configuration's: "N=V; N2=V2" for env_apply
    je 11f
    lea rdi, [rip + cd_snew]
    lea rsi, [rip + .Lsemi]
    call sb_push_cstr
11: lea rdi, [rip + cd_snew]
    mov rsi, r13
    mov rdx, r14
    call sb_push
    lea rdi, [rip + cd_snew]
    mov esi, '='
    call sb_push_byte
    jmp 3f
2:  lea rdi, [rip + cd_snew]    # an environment's: "N = V" LF
    mov rsi, r13
    mov rdx, r14
    call sb_push
    lea rdi, [rip + cd_snew]
    lea rsi, [rip + .Leq]
    call sb_push_cstr
3:  lea edi, [rbx * 2 + 1]
    call cd_vtfp
    mov rdi, rax
    call tf_text
    lea rdi, [rip + cd_snew]
    mov rsi, rax
    call sb_push
    cmp dword ptr [rip + cd_vmode], 0
    je 4f
    lea rdi, [rip + cd_snew]
    mov esi, 10
    call sb_push_byte
4:  inc ebx
    jmp 1b
5:  cmp dword ptr [rip + cd_vmode], 0
    jne 6f
    mov rdi, r12
    mov rsi, [rip + cd_snew + SB_ptr]
    mov rdx, [rip + cd_snew + SB_len]
    call env_apply
    EPILOGUE
6:  mov rdi, r12
    mov rsi, [rip + cd_snew + SB_ptr]
    mov rdx, [rip + cd_snew + SB_len]
    call cd_sbset
    EPILOGUE

# cd_vars_add(): an empty row at the end, its name with the keys
cd_vars_add:
    PROLOGUE
    mov ebx, [rip + cd_nvars]
    cmp ebx, CD_VARS_MAX
    jae 9f
    inc dword ptr [rip + cd_nvars]
    lea edi, [rbx * 2]
    call cd_vtfp
    mov rdi, rax
    call tf_clear
    lea edi, [rbx * 2 + 1]
    call cd_vtfp
    mov rdi, rax
    call tf_clear
    lea eax, [rbx * 2 + CF_VAR]
    mov [rip + cd_focus], eax
    mov dword ptr [rip + cd_dirty], 1
9:  EPILOGUE

# cd_vars_swap(a, b): cells a and b trade places
cd_vars_swap:
    PROLOGUE
    mov ebx, edi
    mov r12d, esi
    mov edi, ebx
    call cd_vtfp
    mov r13, rax
    mov edi, r12d
    call cd_vtfp
    mov r14, rax
    lea rdi, [rip + cd_vswap]
    mov rsi, r13
    mov edx, TF_SIZE
    call memcpy
    mov rdi, r13
    mov rsi, r14
    mov edx, TF_SIZE
    call memcpy
    mov rdi, r14
    lea rsi, [rip + cd_vswap]
    mov edx, TF_SIZE
    call memcpy
    EPILOGUE

# cd_vars_remove(row): that row out, the rest move up
cd_vars_remove:
    PROLOGUE
    mov ebx, edi
1:  lea eax, [rbx + 1]
    cmp eax, [rip + cd_nvars]
    jae 2f
    lea edi, [rbx * 2]
    lea esi, [rbx * 2 + 2]
    call cd_vars_swap
    lea edi, [rbx * 2 + 1]
    lea esi, [rbx * 2 + 3]
    call cd_vars_swap
    inc ebx
    jmp 1b
2:  cmp dword ptr [rip + cd_nvars], 0
    je 9f
    dec dword ptr [rip + cd_nvars]
    call cd_vars_ids
    mov dword ptr [rip + cd_focus], 0
    mov dword ptr [rip + cd_dirty], 1
9:  EPILOGUE

# cd_vars(k, x, y, w, h) -> eax 1 when the form changed under it: a header, each row's Name and Value
#   fields and x, then Add variable; cd_rowextra their height past one row
cd_vars:
    PROLOGUE 64
    mov [rsp], esi
    mov [rsp + 4], edx
    mov [rsp + 8], ecx
    mov [rsp + 12], r8d
    M eax, MI_32                # the x's column
    mov ecx, [rsp + 8]
    sub ecx, eax
    mov eax, ecx
    imul eax, eax, 2
    cdq
    mov ecx, 5
    idiv ecx
    mov [rsp + 16], eax         # Name's width
    mov ecx, [rsp + 8]
    sub ecx, eax
    M eax, MI_32
    sub ecx, eax
    sub ecx, [rip + g_mt + 4*MI_8]
    mov [rsp + 20], ecx         # Value's width
    mov eax, [rsp]
    add eax, [rsp + 16]
    add eax, [rip + g_mt + 4*MI_8]
    mov [rsp + 24], eax         # Value's x
    mov r13d, [rsp + 4]         # y
    xor eax, eax
    cmp dword ptr [rip + cd_nvars], 0
    je 1f
    lea rdi, [rip + g_face_small]   # the header
    mov esi, [rsp]
    mov edx, r13d
    M ecx, MI_24
    lea r8, [rip + .Ll_vname]
    COLOR r9d, T_MUTED
    call ui_text_c
    lea rdi, [rip + g_face_small]
    mov esi, [rsp + 24]
    mov edx, r13d
    M ecx, MI_24
    lea r8, [rip + .Ll_vvalue]
    COLOR r9d, T_MUTED
    call ui_text_c
    add r13d, [rip + g_mt + 4*MI_24]
    M eax, MI_24
1:  mov ecx, [rip + cd_nvars]
    imul ecx, [rsp + 12]
    add eax, ecx
    mov [rip + cd_rowextra], eax
    xor ebx, ebx                # the row
2:  cmp ebx, [rip + cd_nvars]
    jae 5f
    xor r14d, r14d              # its cells: 0 name, 1 value
3:  cmp r14d, 2
    jae 4f
    mov esi, [rsp]
    mov ecx, [rsp + 16]
    lea rdx, [rip + .Lph_vname]
    test r14d, r14d
    jz 31f
    mov esi, [rsp + 24]
    mov ecx, [rsp + 20]
    lea rdx, [rip + .Lph_vvalue]
31: mov [rsp + 28], esi
    mov [rsp + 32], ecx
    mov [rsp + 40], rdx
    lea r15d, [rbx * 2]
    add r15d, r14d              # the cell
    lea edi, [r15 + CF_VAR]
    mov edx, r13d
    mov r8d, [rsp + 12]
    sub r8d, 6
    call cd_press
    lea edi, [rbx + rbx*2]
    add edi, r14d
    add edi, CP_VAR
    mov esi, [rsp + 28]
    mov edx, r13d
    mov ecx, [rsp + 32]
    mov r8d, [rsp + 12]
    sub r8d, 6
    call cd_rect
    mov edi, r15d
    call cd_vtfp
    mov rdi, rax
    mov esi, [rsp + 28]
    mov edx, r13d
    mov ecx, [rsp + 32]
    mov r8d, [rsp + 12]
    sub r8d, 6
    lea eax, [r15 + CF_VAR]
    xor r9d, r9d
    cmp eax, [rip + cd_focus]
    sete r9b
    mov rax, [rsp + 40]
    push rax
    push rax
    call ui_textfield
    add rsp, 16
    inc r14d
    jmp 3b
4:  M ecx, MI_24                # its x
    mov esi, [rsp]
    add esi, [rsp + 8]
    sub esi, ecx
    mov edx, [rsp + 12]
    sub edx, 6
    sub edx, ecx
    sar edx, 1
    add edx, r13d
    lea edi, [rbx + rbx*2 + 2 + CP_VAR]
    mov r8d, IC_CLOSE
    lea r9, [rip + .Lt_var_x]
    call cd_ibtn
    test eax, eax
    jz 41f
    mov edi, ebx
    call cd_vars_remove
    mov eax, 1
    EPILOGUE
41: add r13d, [rsp + 12]
    inc ebx
    jmp 2b
5:  mov edi, CP_VARADD          # Add variable
    mov esi, [rsp]
    mov edx, r13d
    lea rcx, [rip + .Lb_addvar]
    xor r8d, r8d
    call cd_btn
    test eax, eax
    jz 8f
    call cd_vars_add
    mov eax, 1
    EPILOGUE
8:  xor eax, eax
    EPILOGUE

# cd_focustf() -> rax the field with the keys (a field's, a table cell's), 0 none
cd_focustf:
    mov edi, [rip + cd_focus]
    test edi, edi
    jz 8f
    cmp edi, CF_VAR
    jb 1f
    sub edi, CF_VAR
    mov eax, [rip + cd_nvars]
    add eax, eax
    cmp edi, eax
    jae 8f
    jmp cd_vtfp
1:  dec edi
    cmp edi, [rip + cd_nf]
    jae 8f
    lea rdx, [rip + cd_fkind]
    cmp dword ptr [rdx + rdi*4], CK_STEPS
    je 8f
    cmp dword ptr [rdx + rdi*4], CK_VARS
    je 8f
    jmp cd_tfp
8:  xor eax, eax
    ret

# cd_newtask(): a task added (a shell command, to be named and written)
cd_newtask:
    PROLOGUE
    lea rdi, [rip + .Ltpl_task]
    call strlen
    lea rdi, [rip + .Ltpl_task]
    mov rsi, rax
    call cdlg_add_template
    EPILOGUE

# cd_newtask_step(): New task... from a step list's menu: the task added and named in that list
cd_newtask_step:
    PROLOGUE 16
    call cd_apply
    mov eax, [rip + cd_sel]
    mov [rsp], eax
    test eax, eax
    js 9f
    lea rdi, [rip + cd_keyb]    # the list's key
    mov edi, [rip + cd_mfield]
    call cd_fkeyp
    lea rdi, [rip + cd_keyb]
    mov rsi, rax
    call sb_set_cstr_cd
    call cd_newtask
    mov eax, [rip + cd_sel]
    cmp eax, [rsp]
    je 9f
    mov [rsp + 4], eax
    mov edi, [rsp]              # its value, then " | " and the new task's name
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + cd_keyb]
    call cd_z_of
    mov rsi, rax
    call kv_get
    lea rdi, [rip + cd_snew]
    mov rsi, rax
    call cd_sbset
    cmp qword ptr [rip + cd_snew + SB_len], 0
    je 1f
    lea rdi, [rip + cd_snew]
    lea rsi, [rip + .Lbar]
    call sb_push_cstr
1:  mov edi, [rsp + 4]
    call cd_rec
    lea rdi, [rip + cd_snew]
    mov rsi, [rax + SB_ptr]
    mov rdx, [rax + SB_len]
    call sb_push
    mov edi, [rsp]
    call cd_rec
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + cd_keyb]
    call cd_z_of
    mov rsi, rax
    mov rdx, [rip + cd_snew + SB_ptr]
    mov rcx, [rip + cd_snew + SB_len]
    xor r8d, r8d
    call kv_set
9:  EPILOGUE

# sb_set_cstr_cd(sb, cstr): sb = the text
sb_set_cstr_cd:
    PROLOGUE
    mov rbx, rdi
    mov r12, rsi
    call sb_clear
    mov rdi, rbx
    mov rsi, r12
    call sb_push_cstr
    EPILOGUE

# cd_z_of(sb) -> rax its text as a cstr (rdi kept)
cd_z_of:
    push rdi
    push rdi
    mov rdi, rsi
    call cd_z
    pop rdi
    pop rdi
    ret

# cd_find(ptr, len) -> eax the configuration of that name, -1 none
cd_find:
    PROLOGUE
    mov r12, rdi
    mov r13, rsi
    xor ebx, ebx
1:  cmp ebx, [rip + cd_n]
    jae 8f
    mov edi, ebx
    call cd_rec
    mov rdi, [rax + SB_ptr]
    mov rsi, [rax + SB_len]
    mov rdx, r12
    mov rcx, r13
    call str_eq
    test eax, eax
    jnz 2f
    inc ebx
    jmp 1b
2:  mov eax, ebx
    EPILOGUE
8:  mov eax, -1
    EPILOGUE

# cd_steps_parse(k): field k's text ("A | B") into cd_stp and cd_nst (pointing into cd_sval)
cd_steps_parse:
    PROLOGUE
    call cd_tfp
    mov rdi, rax
    call tf_text
    lea rdi, [rip + cd_sval]
    mov rsi, rax
    call cd_sbset
    mov dword ptr [rip + cd_nst], 0
    mov r12, [rip + cd_sval + SB_ptr]
    mov r13, r12
    add r13, [rip + cd_sval + SB_len]
    mov r14, r12                # a step's start
1:  mov r15, r14
2:  cmp r15, r13
    jae 3f
    cmp byte ptr [r15], '|'
    je 3f
    inc r15
    jmp 2b
3:  mov rdi, r14                # [r14, r15) trimmed
    mov rsi, r15
4:  cmp rdi, rsi
    jae 6f
    cmp byte ptr [rdi], ' '
    ja 5f
    inc rdi
    jmp 4b
5:  cmp byte ptr [rsi - 1], ' '
    ja 51f
    dec rsi
    jmp 5b
51: mov eax, [rip + cd_nst]
    cmp eax, CD_STEPS_MAX
    jae 6f
    inc dword ptr [rip + cd_nst]
    shl eax, 4
    lea rcx, [rip + cd_stp]
    mov [rcx + rax], rdi
    sub rsi, rdi
    mov [rcx + rax + 8], rsi
6:  cmp r15, r13
    jae 9f
    lea r14, [r15 + 1]
    jmp 1b
9:  EPILOGUE

# cd_steps_write(k): cd_stp as field k's text, joined by " | "
cd_steps_write:
    PROLOGUE
    mov r12d, edi
    lea rdi, [rip + cd_snew]
    call sb_clear
    xor ebx, ebx
1:  cmp ebx, [rip + cd_nst]
    jae 8f
    test ebx, ebx
    jz 2f
    lea rdi, [rip + cd_snew]
    lea rsi, [rip + .Lbar]
    call sb_push_cstr
2:  mov eax, ebx
    shl eax, 4
    lea rcx, [rip + cd_stp]
    lea rdi, [rip + cd_snew]
    mov rsi, [rcx + rax]
    mov rdx, [rcx + rax + 8]
    call sb_push
    inc ebx
    jmp 1b
8:  mov edi, r12d
    call cd_tfp
    mov rdi, rax
    mov rsi, [rip + cd_snew + SB_ptr]
    mov rdx, [rip + cd_snew + SB_len]
    call tf_set
    mov dword ptr [rip + cd_dirty], 1
    EPILOGUE

# cd_steps_add(k, name cstr): the task at the end of field k's list
cd_steps_add:
    PROLOGUE
    mov ebx, edi
    mov r12, rsi
    mov edi, ebx
    call cd_steps_parse
    mov eax, [rip + cd_nst]
    cmp eax, CD_STEPS_MAX
    jae 9f
    inc dword ptr [rip + cd_nst]
    shl eax, 4
    lea rcx, [rip + cd_stp]
    mov [rcx + rax], r12
    mov rdi, r12
    call strlen
    mov ecx, [rip + cd_nst]
    dec ecx
    shl ecx, 4
    lea rdx, [rip + cd_stp]
    mov [rdx + rcx + 8], rax
    mov edi, ebx
    call cd_steps_write
9:  EPILOGUE

# cd_steps_swap(i): steps i and i + 1 trade places
cd_steps_swap:
    mov eax, edi
    shl eax, 4
    lea rcx, [rip + cd_stp]
    add rcx, rax
    mov rax, [rcx]
    mov rdx, [rcx + 16]
    mov [rcx], rdx
    mov [rcx + 16], rax
    mov rax, [rcx + 8]
    mov rdx, [rcx + 24]
    mov [rcx + 8], rdx
    mov [rcx + 24], rax
    ret

# cd_steps_op(k, i, op): 1 earlier, 2 later, 3 out of the list
cd_steps_op:
    PROLOGUE
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov edi, ebx
    call cd_steps_parse
    cmp r12d, [rip + cd_nst]
    jae 9f
    cmp r13d, 1
    jne 2f
    test r12d, r12d
    jz 9f
    lea edi, [r12 - 1]
    call cd_steps_swap
    jmp 8f
2:  cmp r13d, 2
    jne 3f
    lea eax, [r12 + 1]
    cmp eax, [rip + cd_nst]
    jae 9f
    mov edi, r12d
    call cd_steps_swap
    jmp 8f
3:  lea eax, [r12 + 1]          # out: the rest move up
    cmp eax, [rip + cd_nst]
    jae 4f
    mov edi, r12d
    call cd_steps_swap
    inc r12d
    jmp 3b
4:  dec dword ptr [rip + cd_nst]
8:  mov edi, ebx
    call cd_steps_write
9:  EPILOGUE

# cd_steps_menu(k, x, y): Add task's menu: launch.ini's tasks, the extensions' tasks, New task...
cd_steps_menu:
    PROLOGUE 16
    mov [rip + cd_mfield], edi
    mov [rsp], esi
    mov [rsp + 4], edx
    mov edi, 5
    call cd_menu_begin
    xor ebx, ebx
1:  cmp ebx, [rip + cd_n]
    jae 2f
    mov edi, ebx
    call cd_rec
    mov r12, rax
    lea rdi, [rax + SB_SIZE]
    lea rsi, [rip + .Lk_task]
    call kv_get
    test rax, rax
    jz 11f
    mov rdi, r12
    call cd_z
    mov rdi, rax
    mov rsi, rax
    call cd_menu_item
11: inc ebx
    jmp 1b
2:  lea rdi, [rip + cd_tmp]     # the extensions' tasks, one a line
    call sb_clear
    lea rdi, [rip + cd_tmp]
    call tasks_labels
    mov r12, [rip + cd_tmp + SB_ptr]
    mov r13, r12
    add r13, [rip + cd_tmp + SB_len]
3:  cmp r12, r13
    jae 5f
    mov r14, r12
4:  cmp r14, r13
    jae 41f
    cmp byte ptr [r14], 10
    je 41f
    inc r14
    jmp 4b
41: lea rdi, [rip + cd_tmp2]
    mov rsi, r12
    mov rdx, r14
    sub rdx, r12
    call cd_sbset
    lea rdi, [rip + cd_tmp2]
    call cd_z
    mov rdi, rax
    mov rsi, rax
    call cd_menu_item
    lea r12, [r14 + 1]
    jmp 3b
5:  lea rdi, [rip + .Lm_newtask]
    lea rsi, [rip + .Lv_new]
    call cd_menu_item
    mov edi, [rsp]
    mov esi, [rsp + 4]
    call cd_menu_show
    EPILOGUE

# cd_steps(k, x, y, w, h) -> eax 1 when the form changed under it: field k's tasks, a row each (its
#   icon and name, earlier, later, x), then Add task; cd_rowextra their height past one row
cd_steps:
    PROLOGUE 48
    mov ebx, edi
    mov [rsp], esi
    mov [rsp + 4], edx
    mov [rsp + 8], ecx
    mov [rsp + 12], r8d
    mov edi, ebx
    call cd_fkeyp
    mov rdi, rax
    lea rsi, [rip + .Lk_after]
    call strcmp_eq
    mov [rsp + 20], eax         # 0 Before launch, 1 After session
    imul eax, eax, CD_STEPS_MAX * 4
    add eax, CP_STEP
    mov [rsp + 16], eax         # its first part
    mov edi, ebx
    call cd_steps_parse
    mov eax, [rip + cd_nst]
    imul eax, [rsp + 12]
    mov [rip + cd_rowextra], eax
    xor r12d, r12d              # the step
    mov r13d, [rsp + 4]         # its y
1:  cmp r12d, [rip + cd_nst]
    jae 5f
    mov eax, r12d               # the name as a cstr; a task of launch.ini's or an extension's
    shl eax, 4
    lea rcx, [rip + cd_stp]
    mov rsi, [rcx + rax]
    mov rdx, [rcx + rax + 8]
    mov [rsp + 24], rsi
    mov [rsp + 32], rdx
    mov rdi, rsi
    mov rsi, rdx
    call cd_find
    mov [rsp + 40], eax
    mov edi, [rsp]              # the row, framed
    lea esi, [r13 + 2]
    mov edx, [rsp + 8]
    mov ecx, [rsp + 12]
    sub ecx, 4
    M r8d, MI_4
    COLOR r9d, T_BORDER
    COLOR eax, T_INPUT
    push rax
    push rax
    call gfx_frame
    add rsp, 16
    M r14d, MI_16               # the icon
    mov eax, [rsp + 12]
    sub eax, r14d
    sar eax, 1
    lea edx, [r13 + rax]
    mov esi, [rsp]
    add esi, [rip + g_mt + 4*MI_8]
    mov edi, IC_TERMINAL
    mov ecx, r14d
    COLOR r8d, T_ACCENT
    cmp dword ptr [rsp + 40], 0
    jge 11f
    COLOR r8d, T_MUTED
11: call icon_draw
    mov eax, [rsp + 16]         # the name: a click opens a launch.ini task
    lea edi, [rax + r12*4]
    mov esi, [rsp]
    mov edx, r13d
    mov ecx, [rsp + 8]
    M eax, MI_24
    imul eax, eax, 3
    sub ecx, eax
    mov r8d, [rsp + 12]
    call cd_rect
    mov eax, [rsp + 16]
    lea edi, [rax + r12*4 + ID_CD]
    mov esi, [rsp]
    mov edx, r13d
    mov ecx, [rsp + 8]
    M eax, MI_24
    imul eax, eax, 3
    sub ecx, eax
    mov r8d, [rsp + 12]
    call ui_btn
    mov [rsp + 44], eax
    lea rdi, [rip + cd_tmp2]
    mov rsi, [rsp + 24]
    mov rdx, [rsp + 32]
    call cd_sbset
    lea rdi, [rip + cd_tmp2]
    call cd_z
    mov r8, rax
    lea rdi, [rip + g_face_ui]
    mov esi, [rsp]
    add esi, r14d
    add esi, [rip + g_mt + 4*MI_16]
    mov edx, r13d
    mov ecx, [rsp + 12]
    COLOR r9d, T_FG
    call ui_text_c
    test dword ptr [rsp + 44], UB_CLICK
    jz 12f
    mov edi, [rsp + 40]
    test edi, edi
    js 12f
    call cd_select
    mov eax, 1
    EPILOGUE
12: mov r14d, 1                 # earlier, later, x: from the right, 3 2 1 places in
13: cmp r14d, 3
    ja 19f
    M ecx, MI_24
    mov esi, [rsp]
    add esi, [rsp + 8]
    mov eax, 4
    sub eax, r14d
    imul eax, ecx
    sub esi, eax
    mov edx, [rsp + 12]
    sub edx, ecx
    sar edx, 1
    add edx, r13d
    mov eax, [rsp + 16]
    lea edi, [rax + r12*4]
    add edi, r14d
    lea rax, [rip + step_icons]
    mov r8d, [rax + r14*4 - 4]
    lea rax, [rip + step_tips]
    mov r9, [rax + r14*8 - 8]
    call cd_ibtn
    test eax, eax
    jz 18f
    mov edi, ebx
    mov esi, r12d
    mov edx, r14d
    call cd_steps_op
    mov eax, 1
    EPILOGUE
18: inc r14d
    jmp 13b
19: add r13d, [rsp + 12]
    inc r12d
    jmp 1b
5:  mov edi, [rsp + 20]         # Add task
    add edi, CP_STEPADD
    mov esi, [rsp]
    mov edx, r13d
    lea rcx, [rip + .Lb_addtask]
    xor r8d, r8d
    call cd_btn
    mov [rsp + 44], edx
    test eax, eax
    jnz 6f
    cmp dword ptr [rsp + 20], 0     # Before launch with steps: If one fails Ask Stop Launch anyway
    jne 8f
    cmp dword ptr [rip + cd_nst], 0
    je 8f
    mov esi, [rsp]
    add esi, [rsp + 44]
    add esi, [rip + g_mt + 4*MI_24]
    mov [rsp + 40], esi
    lea rdi, [rip + g_face_small]
    mov edx, r13d
    M ecx, MI_28
    lea r8, [rip + .Ll_iffails]
    COLOR r9d, T_MUTED
    call ui_text_c
    lea edi, [rax + 0]
    add edi, [rip + g_mt + 4*MI_8]
    mov esi, r13d
    lea rdx, [rip + bfails_choice]
    call cd_choice
    jmp 8f
6:  mov edi, ebx
    mov esi, [rsp]
    mov edx, r13d
    add edx, [rsp + 12]
    call cd_steps_menu
8:  xor eax, eax
    EPILOGUE

# cd_checkbox(x, y, on, label cstr): a box (filled with a check when on) and its label, MI_32 high
cd_checkbox:
    PROLOGUE 16
    mov r12d, edi
    mov r13d, esi
    mov r14d, edx
    mov r15, rcx
    M ebx, MI_16
    M eax, MI_32
    sub eax, ebx
    sar eax, 1
    lea esi, [r13 + rax]
    mov [rsp], esi
    mov edi, r12d
    mov edx, ebx
    mov ecx, ebx
    M r8d, MI_4
    COLOR r9d, T_BORDER
    COLOR eax, T_INPUT
    test r14d, r14d
    jz 1f
    COLOR r9d, T_ACCENT
    COLOR eax, T_ACCENT
1:  push rax
    push rax
    call gfx_frame
    add rsp, 16
    test r14d, r14d
    jz 2f
    mov edi, IC_CHECK
    mov esi, r12d
    mov edx, [rsp]
    mov ecx, ebx
    COLOR r8d, T_ACCENT_FG
    call icon_draw
2:  lea rdi, [rip + g_face_ui]
    lea esi, [r12 + rbx]
    add esi, [rip + g_mt + 4*MI_8]
    mov edx, r13d
    M ecx, MI_32
    mov r8, r15
    COLOR r9d, T_FG
    call ui_text_c
    EPILOGUE

# cd_menubtn(part, x, y, label cstr) -> eax its right edge, edx 1 when clicked: a label and a chevron
#   that open a menu
cd_menubtn:
    PROLOGUE 32
    mov ebx, edi
    mov r12d, esi
    mov r13d, edx
    mov r14, rcx
    mov rdi, r14
    call strlen
    lea rdi, [rip + g_face_ui]
    mov rsi, r14
    mov rdx, rax
    call text_width
    M ecx, MI_40
    add eax, ecx
    mov r15d, eax
    mov edi, ebx
    mov esi, r12d
    mov edx, r13d
    mov ecx, r15d
    M r8d, MI_32
    call cd_rect
    lea edi, [rbx + ID_CD]
    mov esi, r12d
    mov edx, r13d
    mov ecx, r15d
    M r8d, MI_32
    call ui_btn
    mov [rsp], eax
    COLOR r9d, T_INPUT
    test dword ptr [rsp], UB_HOVER
    jz 1f
    COLOR r9d, T_HOVER
1:  push r9
    push r9
    mov edi, r12d
    mov esi, r13d
    mov edx, r15d
    M ecx, MI_32
    M r8d, MI_RADIUS
    COLOR r9d, T_BORDER
    call gfx_frame
    add rsp, 16
    lea rdi, [rip + g_face_ui]
    mov esi, r12d
    add esi, [rip + g_mt + 4*MI_12]
    mov edx, r13d
    M ecx, MI_32
    mov r8, r14
    COLOR r9d, T_FG
    call ui_text_c
    M ecx, MI_16
    mov esi, r12d
    add esi, r15d
    sub esi, ecx
    sub esi, [rip + g_mt + 4*MI_6]
    M eax, MI_32
    sub eax, ecx
    sar eax, 1
    lea edx, [r13 + rax]
    mov edi, IC_CHEV_D
    COLOR r8d, T_MUTED
    call icon_draw
    lea eax, [r12 + r15]
    xor edx, edx
    test dword ptr [rsp], UB_CLICK
    setnz dl
    EPILOGUE

# ---------------- keys ----------------

# cdlg_key(keysym, cp, mods) -> eax: every key while it is open (Escape cancels; Tab and Shift+Tab
#   move between the list and the fields; Enter in a field applies it; Delete in the list removes)
FN cdlg_key
    PROLOGUE
    xor eax, eax
    cmp dword ptr [rip + cd_open], 0
    je 9f
    mov r12d, edi
    mov r13d, esi
    mov r14d, edx
    call palette_is_open        # the templates over it take their keys
    test eax, eax
    jnz 8f
    cmp r12d, KEY_ESCAPE
    jne 1f
    call cd_close
    jmp 7f
1:  cmp r12d, KEY_TAB
    je 2f
    cmp r12d, KEY_ISO_LEFT_TAB
    jne 3f
    mov ebx, -1
    jmp 21f
2:  mov ebx, 1
    test r14d, MOD_SHIFT
    jz 21f
    mov ebx, -1
21: mov eax, [rip + cd_focus]   # in a table: its next cell, past its ends the fields around it
    cmp eax, CF_VAR
    jb 211f
    sub eax, CF_VAR
    add eax, ebx
    js 210f
    mov ecx, [rip + cd_nvars]
    add ecx, ecx
    cmp eax, ecx
    jae 210f
    add eax, CF_VAR
    mov [rip + cd_focus], eax
    jmp 7f
210: mov eax, [rip + cd_vfield]
    inc eax
    mov [rip + cd_focus], eax
211: call cd_apply
    call cd_layout
    mov ecx, [rip + cd_nf]
    inc ecx                     # 0 the list, 1..nf the fields
22: mov eax, [rip + cd_focus]   # the next one that takes text (a checkbox is passed over)
    add eax, ebx
    test eax, eax
    jns 23f
    add eax, ecx
23: cmp eax, ecx
    jb 24f
    sub eax, ecx
24: mov [rip + cd_focus], eax
    test eax, eax
    jz 7f
    lea rdx, [rip + cd_fkind]
    cmp dword ptr [rdx + rax*4 - 4], CK_BOOL
    je 22b
    cmp dword ptr [rdx + rax*4 - 4], CK_STEPS
    je 22b
    cmp dword ptr [rdx + rax*4 - 4], CK_VARS
    jne 7f
    mov edx, [rip + cd_nvars]   # a table: its first cell (its last going back), none: past it
    test edx, edx
    jz 22b
    mov eax, CF_VAR
    test ebx, ebx
    jns 25f
    lea eax, [rdx * 2 + CF_VAR - 1]
25: mov [rip + cd_focus], eax
    jmp 7f
3:  mov eax, [rip + cd_focus]
    test eax, eax
    jnz 5f
    cmp r12d, KEY_DELETE        # the list
    je 31f
    cmp r12d, KEY_BACKSPACE
    jne 32f
31: call cd_remove
    jmp 7f
32: cmp r12d, KEY_RETURN        # Enter: its name
    je 33f
    cmp r12d, KEY_KP_ENTER
    jne 34f
33: mov dword ptr [rip + cd_focus], 1
    jmp 7f
34: mov rdi, [rip + cd_tree]
    test rdi, rdi
    jz 7f
    mov esi, r12d
    mov edx, r13d
    mov ecx, r14d
    call tree_key
    jmp 7f
5:  cmp r12d, KEY_RETURN        # a field: Enter applies it
    je 51f
    cmp r12d, KEY_KP_ENTER
    jne 52f
51: call cd_apply
    call cd_layout
    jmp 7f
52: call cd_focustf
    test rax, rax
    jz 7f
    mov rdi, rax
    mov esi, r12d
    mov edx, r13d
    mov ecx, r14d
    call tf_key
    test eax, eax
    jz 7f
    mov dword ptr [rip + cd_dirty], 1
7:  mov dword ptr [rip + g_dirty], 1
    mov eax, 1
9:  EPILOGUE
8:  xor eax, eax
    EPILOGUE

# cdlg_field() -> rax the field with the keys, or 0
FN cdlg_field
    xor eax, eax
    cmp dword ptr [rip + cd_open], 0
    je 1f
    mov edi, [rip + cd_focus]
    test edi, edi
    jz 1f
    jmp cd_focustf
1:  ret

# ---------------- headless ----------------

# cdlg_dump(sb): "cfgdialog open=N sel=N focus=N n=N dirty=N", "config I name=NAME type=TYPE" per
#   configuration, "field K key=KEY kind=N option=N text=TEXT" per field, "lines" and the selected
#   one's lines, "part P x y w h" for the parts as last drawn
FN cdlg_dump
    PROLOGUE
    mov rbx, rdi
    mov rdi, rbx
    lea rsi, [rip + .Ld_open]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, [rip + cd_open]
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_sel]
    call sb_push_cstr
    mov rdi, rbx
    movsxd rsi, dword ptr [rip + cd_sel]
    call push_int
    mov rdi, rbx
    lea rsi, [rip + .Ld_focus]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, [rip + cd_focus]
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_n]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, [rip + cd_n]
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_dirty]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, [rip + cd_dirty]
    call sb_push_u64
    mov rdi, rbx
    mov esi, 10
    call sb_push_byte
    xor r12d, r12d
1:  cmp r12d, [rip + cd_n]
    jae 2f
    mov rdi, rbx
    lea rsi, [rip + .Ld_config]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, r12d
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_name]
    call sb_push_cstr
    mov edi, r12d
    call cd_rec
    mov rdi, rbx
    mov rsi, [rax + SB_ptr]
    mov rdx, [rax + SB_len]
    call sb_push
    mov rdi, rbx
    lea rsi, [rip + .Ld_type]
    call sb_push_cstr
    mov edi, r12d
    lea rsi, [rip + cd_tmp]
    call cd_type
    mov rdi, rbx
    mov rsi, [rip + cd_tmp + SB_ptr]
    mov rdx, [rip + cd_tmp + SB_len]
    call sb_push
    mov rdi, rbx
    mov esi, 10
    call sb_push_byte
    inc r12d
    jmp 1b
2:  xor r12d, r12d
3:  cmp r12d, [rip + cd_nf]
    jae 4f
    mov rdi, rbx
    lea rsi, [rip + .Ld_field]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, r12d
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_key]
    call sb_push_cstr
    mov edi, r12d
    call cd_fkeyp
    mov rdi, rbx
    mov rsi, rax
    call sb_push_cstr
    mov rdi, rbx
    lea rsi, [rip + .Ld_kind]
    call sb_push_cstr
    lea rax, [rip + cd_fkind]
    mov esi, [rax + r12*4]
    mov rdi, rbx
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_opt]
    call sb_push_cstr
    lea rax, [rip + cd_fopt]
    mov esi, [rax + r12*4]
    mov rdi, rbx
    call sb_push_u64
    mov rdi, rbx
    lea rsi, [rip + .Ld_text]
    call sb_push_cstr
    mov edi, r12d
    call cd_tfp
    mov rdi, rax
    call tf_text
    mov rdi, rbx
    mov rsi, rax
    call sb_push
    mov rdi, rbx
    mov esi, 10
    call sb_push_byte
    inc r12d
    jmp 3b
4:  xor r12d, r12d             # "var R NAME=VALUE" for the table's rows
41: cmp r12d, [rip + cd_nvars]
    jae 42f
    mov rdi, rbx
    lea rsi, [rip + .Ld_var]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, r12d
    call sb_push_u64
    mov rdi, rbx
    mov esi, ' '
    call sb_push_byte
    lea edi, [r12 * 2]
    call cd_vtfp
    mov rdi, rax
    call tf_text
    mov rdi, rbx
    mov rsi, rax
    call sb_push
    mov rdi, rbx
    mov esi, '='
    call sb_push_byte
    lea edi, [r12 * 2 + 1]
    call cd_vtfp
    mov rdi, rax
    call tf_text
    mov rdi, rbx
    mov rsi, rax
    call sb_push
    mov rdi, rbx
    mov esi, 10
    call sb_push_byte
    inc r12d
    jmp 41b
42: mov edi, [rip + cd_sel]
    test edi, edi
    js 5f
    cmp edi, [rip + cd_n]
    jae 5f
    mov rdi, rbx
    lea rsi, [rip + .Ld_lines]
    call sb_push_cstr
    mov edi, [rip + cd_sel]
    call cd_rec
    mov rdi, rbx
    mov rsi, [rax + SB_SIZE + SB_ptr]
    mov rdx, [rax + SB_SIZE + SB_len]
    call sb_push
5:  xor r12d, r12d
6:  cmp r12d, CP_MAX
    jae 9f
    mov eax, r12d
    shl eax, 4
    lea r13, [rip + cd_rects]
    add r13, rax
    cmp dword ptr [r13 + 8], 0
    je 7f
    mov rdi, rbx
    lea rsi, [rip + .Ld_part]
    call sb_push_cstr
    mov rdi, rbx
    mov esi, r12d
    call sb_push_u64
    xor r14d, r14d
61: mov rdi, rbx
    mov esi, ' '
    call sb_push_byte
    mov rdi, rbx
    movsxd rsi, dword ptr [r13 + r14*4]
    call push_int
    inc r14d
    cmp r14d, 4
    jb 61b
    mov rdi, rbx
    mov esi, 10
    call sb_push_byte
7:  inc r12d
    jmp 6b
9:  EPILOGUE

# push_int(sb, signed value)
push_int:
    test rsi, rsi
    jns 1f
    push rdi
    push rsi
    mov esi, '-'
    call sb_push_byte
    pop rsi
    pop rdi
    neg rsi
1:  jmp sb_push_u64

.section .rodata
.p2align 3
cd_tree_ops: .quad 0, 0, cd_tree_sel, 0, 0, 0, 0, 0, 0
cd_mpicks:
    .quad cd_mp0
    .quad cd_mp1
    .quad cd_mp2
    .quad cd_mp3
    .quad cd_mp4
    .quad cd_mp5
    .quad cd_mp6
    .quad cd_mp7
    .quad cd_mp8
    .quad cd_mp9
    .quad cd_mp10
    .quad cd_mp11
    .quad cd_mp12
    .quad cd_mp13
    .quad cd_mp14
    .quad cd_mp15
    .quad cd_mp16
    .quad cd_mp17
    .quad cd_mp18
    .quad cd_mp19
    .quad cd_mp20
    .quad cd_mp21
    .quad cd_mp22
    .quad cd_mp23
    .quad cd_mp24
    .quad cd_mp25
    .quad cd_mp26
    .quad cd_mp27
    .quad cd_mp28
    .quad cd_mp29
    .quad cd_mp30
    .quad cd_mp31
    .quad cd_mp32
    .quad cd_mp33
    .quad cd_mp34
    .quad cd_mp35
    .quad cd_mp36
    .quad cd_mp37
    .quad cd_mp38
    .quad cd_mp39
    .quad cd_mp40
    .quad cd_mp41
    .quad cd_mp42
    .quad cd_mp43
    .quad cd_mp44
    .quad cd_mp45
    .quad cd_mp46
    .quad cd_mp47
# the list's buttons: part, icon, tooltip, handler
list_btns:
    .long CP_ADD, IC_PLUS
    .quad .Lt_add, cd_add
    .long CP_REMOVE, IC_MINUS
    .quad .Lt_remove, cd_remove
    .long CP_COPY, IC_CFG_COPY
    .quad .Lt_copy, cd_copy
    .long CP_UP, IC_ARROW_UP
    .quad .Lt_up, cd_up
    .long CP_DOWN, IC_ARROW_DN
    .quad .Lt_down, cd_down
    .long CP_SORT, IC_CFG_SORT
    .quad .Lt_sort, cd_sort
    .long 0, 0
    .quad 0, 0
# keys the form shows on its own (not as options)
std_keys: .quad .Lk_type, .Lk_request, .Lk_mode, .Lk_program, .Lk_module, .Lk_args, .Lk_cwd
    .quad .Lk_server, .Lk_port, .Lk_processId, .Lk_pid, .Lk_compound, .Lk_envFile, .Lk_before
    .quad .Lk_after, .Lk_buildFlags, .Lk_logFile, .Lk_beforeFails, 0
task_keys: .quad .Lk_task, .Lk_command, 0
# the choices a task's and an input's form offer: key, count, first part, the words, the labels
task_choice: .quad .Lk_task
    .long 3, CP_KIND
    .quad .Lw_shell, .Lw_node, .Lw_python, .Lb_shell, .Lb_node, .Lb_python
bfails_choice: .quad .Lk_beforeFails
    .long 3, CP_BFAILS
    .quad .Lw_ask, .Lw_stop, .Lw_launch, .Lb_ask, .Lb_stop, .Lb_launchany
# attach: the key and its label, the first the section has (else the first)
attach_keys: .quad .Lk_server, .Ll_server, .Lk_port, .Ll_port, .Lk_processId, .Ll_process
    .quad .Lk_pid, .Ll_process, 0, 0
# options the dialog names: key, label
opt_labels: .quad .Lk_envFile, .Ll_envfile, .Lk_before, .Ll_before, .Lk_after, .Ll_after
    .quad .Lk_stopOnEntry, .Ll_stop, .Lk_beforeFails, .Ll_bfails, 0, 0
# Modify options' first entries: label, "key\tdefault", key
base_opts: .quad .Lm_bfails, .Lo_bfails, .Lk_beforeFails
    .quad 0, 0, 0
.Ltitle: .asciz "Run/Debug Configurations"
step_icons: .long IC_ARROW_UP, IC_ARROW_DN, IC_CLOSE
step_tips: .quad .Lt_step_up, .Lt_step_down, .Lt_step_x
.Lb_shell: .asciz "Shell"
.Lk_logFile: .asciz "logFile"
.Ll_logfile: .asciz "Save output to file:"
.Lph_logfile: .asciz "logs/run.log"
.Lh_logfile: .asciz "The program's output and errors are appended, each session under its name."
.Lm_addtask: .asciz "Task (shell, Node or Python)"
.Lm_addenv: .asciz "Environment (variables, as Postman's)"
.Lw_environment: .asciz "environment"
.Ltypes_tail: .asciz "task\nenvironment\n"
.Ll_envsg: .asciz "Environments"
.Lenvp_hdr: .asciz "env: "
.Ltpl_env: .asciz "[env: New environment]\n"
.Ll_vars: .asciz "Variables:"
.Lh_vars: .asciz "Use one as ${NAME} in any field of any configuration."
.Lb_setactive: .asciz "Set as active"
.Lb_active: .asciz "\342\234\223 Active"
.Lh_active: .asciz "The active one's variables also reach every program's environment."
.Ll_vname: .asciz "Name"
.Ll_vvalue: .asciz "Value"
.Lph_vname: .asciz "API_URL"
.Lph_vvalue: .asciz "http://localhost:8080"
.Lb_addvar: .asciz "+  Add variable"
.Lt_var_x: .asciz "Remove this variable"
.Ll_iffails: .asciz "If one fails:"
.Lw_ask: .asciz "ask"
.Lw_stop: .asciz "stop"
.Lw_launch: .asciz "launch"
.Lb_ask: .asciz "Ask"
.Lb_stop: .asciz "Stop"
.Lb_launchany: .asciz "Launch anyway"
.Lb_node: .asciz "Node"
.Lb_python: .asciz "Python"
.Lw_shell: .asciz "shell"
.Lw_node: .asciz "node"
.Lw_python: .asciz "python"
.Lk_task: .asciz "task"
.Lk_command: .asciz "command"
.Ll_tasksg: .asciz "Tasks"
.Ll_command: .asciz "Command:"
.Ll_script: .asciz "Script:"
.Lph_command: .asciz "make build"
.Lph_script: .asciz "scripts/seed.js"
.Lb_addtask: .asciz "+  Add task"
.Lm_newtask: .asciz "New task\342\200\246"
.Lv_new: .byte 1, 0
.Lbar: .asciz " | "
.Lt_newtask: .asciz "New task"
.Lt_step_up: .asciz "Run earlier"
.Lt_step_down: .asciz "Run later"
.Lt_step_x: .asciz "Remove from the list"
.Ltpl_task: .asciz "[New task]\ntask = shell\ncommand = \n"
.Lf_launch: .asciz "/.rhun/launch.ini"
.Leq: .asciz " = "
.Lsemi: .asciz "; "
.Lenvp: .asciz "env."
.Lparen: .asciz " ("
.Lempty: .asciz ""
.Lid_t: .asciz "t:"
.Lid_c: .asciz "c:"
.Lk_type: .asciz "type"
.Lk_request: .asciz "request"
.Lk_mode: .asciz "mode"
.Lk_program: .asciz "program"
.Lk_module: .asciz "module"
.Lk_args: .asciz "args"
.Lk_buildFlags: .asciz "buildFlags"
.Ll_buildflags: .asciz "Build flags:"
.Lph_buildflags: .asciz "-tags=integration -race"
.Lk_env: .asciz "env"
.Lk_cwd: .asciz "cwd"
.Lk_server: .asciz "server"
.Lk_port: .asciz "port"
.Lk_processId: .asciz "processId"
.Lk_pid: .asciz "pid"
.Lk_compound: .asciz "compound"
.Lk_envFile: .asciz "envFile"
.Lk_before: .asciz "before"
.Lk_after: .asciz "after"
.Lk_stopOnEntry: .asciz "stopOnEntry"
.Lk_beforeFails: .asciz "beforeFails"
.Lw_attach: .asciz "attach"
.Lw_test: .asciz "test"
.Lw_pytest: .asciz "pytest"
.Lw_bool: .asciz "bool"
.Lw_yes: .asciz "yes"
.Lw_no: .asciz "no"
.Lo_envfile: .asciz "envFile\t${project}/.env"
.Lo_before: .asciz "before\t"
.Lo_after: .asciz "after\t"
.Lo_bfails: .asciz "beforeFails\tstop"
.Ll_name: .asciz "Name:"
.Ll_program: .asciz "Program:"
.Ll_module: .asciz "Module:"
.Ll_args: .asciz "Arguments:"
.Ll_cwd: .asciz "Working directory:"
.Ll_env: .asciz "Environment variables:"
.Ll_server: .asciz "Server (host:port):"
.Ll_port: .asciz "Port:"
.Ll_process: .asciz "Process:"
.Ll_compound: .asciz "Configurations:"
.Ll_envfile: .asciz "Paths to .env files:"
.Ll_before: .asciz "Before launch:"
.Ll_after: .asciz "After session:"
.Ll_bfails: .asciz "If before fails:"
.Lm_envfile: .asciz "Paths to .env files"
.Lm_before: .asciz "Before launch (tasks, A | B)"
.Lm_after: .asciz "After the session ends (tasks, A | B)"
.Lm_bfails: .asciz "If a before task fails (ask, stop, launch)"
.Ll_stop: .asciz "Stop on entry"
.Ll_mode: .asciz "Mode: "
.Ll_default: .asciz "default"
.Ll_notype: .asciz "No debugger"
.Ll_compoundg: .asciz "Compound"
.Lph_text: .asciz ""
.Lph_env: .asciz "VAR=value; VAR1=value1"
.Lph_envfile: .asciz "${project}/.env"
.Lh_env: .asciz "On top of the active environment's variables; these win."
.Lh_envfile: .asciz "Loaded first; the variables above win."
.Lph_tasks: .asciz "Tasks, in order: build | migrate db"
.Lb_ok: .asciz "OK"
.Lb_apply: .asciz "Apply"
.Lb_cancel: .asciz "Cancel"
.Lb_run: .asciz "Run"
.Lb_debug: .asciz "Debug"
.Lb_launch: .asciz "Launch"
.Lb_attach: .asciz "Attach"
.Lb_modify: .asciz "Modify options"
.Lt_add: .asciz "Add New Configuration"
.Lt_remove: .asciz "Remove Configuration"
.Lt_copy: .asciz "Copy Configuration"
.Lt_up: .asciz "Move Up"
.Lt_down: .asciz "Move Down"
.Lt_sort: .asciz "Sort by Name"
.Lt_cancel: .asciz "Close without saving"
.Lt_runas: .asciz "Run or Debug"
.Lt_remove_opt: .asciz "Remove this option"
.Lsaved: .asciz "Saved to .rhun/launch.ini \302\267 "
.Lopen: .asciz "Open file"
.Lunsaved: .asciz "Unsaved changes"
.Lunwritten: .asciz "launch.ini could not be written"
.Lnone: .asciz "No configuration yet: + adds one from an installed debugger's templates"
.Ld_open: .asciz "cfgdialog open="
.Ld_sel: .asciz " sel="
.Ld_focus: .asciz " focus="
.Ld_n: .asciz " n="
.Ld_dirty: .asciz " dirty="
.Ld_config: .asciz "config "
.Ld_name: .asciz " name="
.Ld_type: .asciz " type="
.Ld_field: .asciz "field "
.Ld_key: .asciz " key="
.Ld_kind: .asciz " kind="
.Ld_opt: .asciz " option="
.Ld_text: .asciz " text="
.Ld_lines: .asciz "lines\n"
.Ld_var: .asciz "var "
.Ld_part: .asciz "part "
.text
