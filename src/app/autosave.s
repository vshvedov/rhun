# Auto save: a debounce after the last edit, and saves when focus leaves the editor.
# Only text documents with a file are touched. Saves go through the managed queue
# (app_save_start) so format on save, code actions and extensions still run; the
# SAVE_QUIET flag keeps the otherwise unavoidable "Saved" toast from repeating.
.include "rhun.inc"

.equ AS_FAIL_MAX, 64

.data
.p2align 2
autosave_focus_prev: .long -1     # the focus before this tick, for editor -> somewhere else

.bss
.p2align 3
as_fail_ids: .zero AS_FAIL_MAX * 8
as_fail_vers: .zero AS_FAIL_MAX * 8
as_fail_n: .quad 0

.text

# as_fail_seen(doc) -> eax 1 when this version was already tried. A failed auto save is
# not retried every delay; the next edit gives it a new version and a new attempt.
FN as_fail_seen
    PROLOGUE
    mov rbx, rdi
    mov r12, [rbx + DOC_id]
    mov r13, [rbx + DOC_version]
    xor r14d, r14d
1:  cmp r14, [rip + as_fail_n]
    jae 9f
    lea rax, [rip + as_fail_ids]
    cmp [rax + r14*8], r12
    jne 2f
    lea rax, [rip + as_fail_vers]
    cmp [rax + r14*8], r13
    je 8f
2:  inc r14
    jmp 1b
8:  mov eax, 1
    EPILOGUE
9:  xor eax, eax
    EPILOGUE

FN as_fail_add
    PROLOGUE
    mov rbx, rdi
    mov r12, [rbx + DOC_id]
    mov r13, [rbx + DOC_version]
    xor r14d, r14d
1:  cmp r14, [rip + as_fail_n]
    jae 3f
    lea rax, [rip + as_fail_ids]
    cmp [rax + r14*8], r12
    je 2f
    inc r14
    jmp 1b
2:  lea rax, [rip + as_fail_vers]
    mov [rax + r14*8], r13
    EPILOGUE
3:  mov rax, [rip + as_fail_n]
    cmp rax, AS_FAIL_MAX
    jb 41f
    xor r14d, r14d               # full: reuse the oldest slot
    jmp 42f
41: mov r14, rax
    inc qword ptr [rip + as_fail_n]
42: lea rax, [rip + as_fail_ids]
    mov [rax + r14*8], r12
    lea rax, [rip + as_fail_vers]
    mov [rax + r14*8], r13
    EPILOGUE

# as_due(doc) -> eax 1 when a text document could be auto saved. Cheap checks only:
# the timeout asks this once a frame, without touching the file system.
FN as_due
    PROLOGUE
    mov rbx, rdi
    test rbx, rbx
    jz 9f
    cmp qword ptr [rbx + DOC_path], 0
    je 9f
    test dword ptr [rbx + DOC_flags], DF_READONLY | DF_DISK_CHANGED
    jnz 9f
    mov rdi, rbx
    call doc_dirty
    test eax, eax
    jz 9f
    mov rdi, rbx
    call save_pending
    test eax, eax
    jnz 9f
    mov rdi, rbx
    call as_fail_seen
    test eax, eax
    jnz 9f
    mov eax, 1
    EPILOGUE
9:  xor eax, eax
    EPILOGUE

# as_eligible(doc) -> eax 1 when it can be written now. Unlike as_due this also asks
# whether the file itself is read-only, and never prompts about it.
FN as_eligible
    PROLOGUE
    mov rbx, rdi
    call as_due
    test eax, eax
    jz 9f
    mov rdi, rbx
    call doc_readonly
    test eax, eax
    jnz 9f
    mov eax, 1
    EPILOGUE
9:  xor eax, eax
    EPILOGUE

# A question (Save As, unsaved files on close or quit) owns the keyboard then. Auto save
# must not quietly answer it by writing the files it asks about.
FN as_dialog_open
    mov eax, [rip + g_focus]
    cmp eax, FOCUS_DIALOG
    je 1f
    cmp eax, FOCUS_PROMPT
    je 1f
    cmp dword ptr [rip + g_quit], 0
    jne 1f
    xor eax, eax
    ret
1:  mov eax, 1
    ret

FN autosave_save_doc
    PROLOGUE
    mov rbx, rdi
    call as_eligible
    test eax, eax
    jz 9f
    mov rdi, rbx
    call as_fail_add
    mov rdi, rbx
    mov esi, SAVE_QUIET
    xor edx, edx
    xor ecx, ecx
    call app_save_start
9:  EPILOGUE

FN autosave_save_all
    PROLOGUE
    xor ebx, ebx
1:  cmp rbx, [rip + g_tabs + VEC_len]
    jae 9f
    mov rdi, rbx
    call tab_at
    cmp qword ptr [rax + TAB_kind], TAB_DOC
    jne 2f
    mov rdi, [rax + TAB_doc]
    call autosave_save_doc
2:  inc rbx
    jmp 1b
9:  EPILOGUE

# autosave_timeout() -> eax milliseconds until the next due save, or -1.
FN autosave_timeout
    PROLOGUE
    cmp dword ptr [rip + cfg_auto_save], 0
    je .Lat_none
    call as_dialog_open
    test eax, eax
    jnz .Lat_none
    call time_ms
    mov r15, rax
    mov r14, -1
    xor ebx, ebx
1:  cmp rbx, [rip + g_tabs + VEC_len]
    jae .Lat_done
    mov rdi, rbx
    call tab_at
    cmp qword ptr [rax + TAB_kind], TAB_DOC
    jne 2f
    mov r13, [rax + TAB_doc]
    mov rdi, r13
    call as_due
    test eax, eax
    jz 2f
    mov rax, r15
    sub rax, [r13 + DOC_lastedit]
    movsxd rcx, dword ptr [rip + cfg_auto_save_delay]
    cmp rax, rcx
    jae .Lat_zero
    sub rcx, rax
    cmp r14, -1
    je 3f
    cmp rcx, r14
    jge 2f
3:  mov r14, rcx
2:  inc rbx
    jmp 1b
.Lat_zero:
    xor eax, eax
    EPILOGUE
.Lat_done:
    mov eax, r14d
    EPILOGUE
.Lat_none:
    mov eax, -1
    EPILOGUE

FN autosave_tick
    PROLOGUE
    cmp dword ptr [rip + cfg_auto_save], 0
    je 9f
    mov eax, [rip + g_focus]
    mov ecx, [rip + autosave_focus_prev]
    mov [rip + autosave_focus_prev], eax
    cmp dword ptr [rip + cfg_auto_save_on_focus], 0
    je .Ltimer
    cmp ecx, FOCUS_EDITOR
    jne .Ltimer
    cmp eax, FOCUS_EDITOR
    je .Ltimer
    call as_dialog_open
    test eax, eax
    jnz .Ltimer
    call autosave_save_all
.Ltimer:
    call as_dialog_open
    test eax, eax
    jnz 9f
    call time_ms
    mov r15, rax
    xor ebx, ebx
1:  cmp rbx, [rip + g_tabs + VEC_len]
    jae 9f
    mov rdi, rbx
    call tab_at
    cmp qword ptr [rax + TAB_kind], TAB_DOC
    jne 2f
    mov r13, [rax + TAB_doc]
    mov rdi, r13
    call as_due
    test eax, eax
    jz 2f
    mov rax, r15
    sub rax, [r13 + DOC_lastedit]
    movsxd rcx, dword ptr [rip + cfg_auto_save_delay]
    cmp rax, rcx
    jb 2f
    mov rdi, r13
    call autosave_save_doc
2:  inc rbx
    jmp 1b
9:  EPILOGUE

# The window lost the keyboard. Save now instead of waiting out the debounce.
FN autosave_window_focus
    PROLOGUE
    cmp dword ptr [rip + cfg_auto_save], 0
    je 9f
    cmp dword ptr [rip + cfg_auto_save_on_focus], 0
    je 9f
    call as_dialog_open
    test eax, eax
    jnz 9f
    call autosave_save_all
9:  EPILOGUE
