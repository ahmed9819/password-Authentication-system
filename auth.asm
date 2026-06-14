; =====================================================================
; ASSEMBLY LANGUAGE PASSWORD AUTHENTICATION SYSTEM (GUI + FILE STORAGE)
; =====================================================================
; Target Environment: EMU8086, MASM, or TASM (16-bit Real Mode DOS)
; Features:
;   - Clean text-based GUI (color menu, window borders, centered titles)
;   - Secure login (masked password entry, max 3 attempts)
;   - Sign up with validation (min 8 chars password, unique username)
;   - Forgot password (retrieval + reset option)
;   - Delete account (credentials verification before removal)
;   - Persistent storage in user.txt
; =====================================================================

.model small
.stack 100h

.data
    ; --- File Storage Settings ---
    filename db 'user.txt', 0
    file_handle dw 0
    file_size dw 0
    colon_str db ':'
    newline_str db 0Dh, 0Ah
    
    ; --- Buffers ---
    input_user db 51 dup(0)
    input_pass db 51 dup(0)
    current_user db 51 dup(0)
    temp_pass_display db 51 dup(0)
    
    ; Buffers for file read/rewrite (2KB limit)
    file_buffer db 2049 dup(0)
    temp_buffer db 2049 dup(0)
    
    ; --- Session & State Variables ---
    attempts_left db 3
    update_mode db 0          ; 0 = Delete user, 1 = Update password
    
    ; --- Layout Variables ---
    win_t db 0                ; Top row
    win_l db 0                ; Left column
    win_w db 0                ; Width
    win_h db 0                ; Height

    ; --- GUI Strings ($-terminated for INT 21h AH=09h) ---
    msg_title db ' PASSWORD AUTHENTICATION SYSTEM $'
    msg_menu1 db '1. Sign Up (Register)$'
    msg_menu2 db '2. Sign In (Login)$'
    msg_menu3 db '3. Forgot Password$'
    msg_menu4 db '4. Delete Account$'
    msg_menu5 db '5. Exit$'
    msg_prompt db 'Please select an option: [ ]$'
    
    msg_signup_title db ' REGISTER NEW ACCOUNT $'
    msg_signin_title db ' ACCOUNT SIGN IN $'
    msg_forgot_title db ' FORGOT PASSWORD RETRIEVAL $'
    msg_delete_title db ' DELETE ACCOUNT $'
    msg_dash_title db ' SECURE USER DASHBOARD $'
    msg_session_title db ' SESSION INFORMATION $'
    msg_logout_title db ' LOGGING OUT $'
    msg_exit_title db ' EXIT SYSTEM $'
    
    msg_user_prompt db 'Enter Username: $'
    msg_pass_prompt db 'Enter Password (min 8 chars): $'
    msg_pass_prompt_simple db 'Enter Password: $'
    
    msg_err_pwd_len db 'Error: Password must be at least 8 characters!$'
    msg_err_user_exists db 'Error: Username already exists!$'
    msg_err_user_not_found db 'Error: Username not found!$'
    msg_err_wrong_pass db 'Error: Incorrect username or password!$'
    msg_err_empty_user db 'Error: Username cannot be empty!$'
    
    msg_success_signup db 'Sign Up Successful! Saved to user.txt.$'
    msg_success_signin db 'Login Successful! Access Granted.$'
    msg_success_delete db 'Account deleted successfully!$'
    
    msg_forgot_display db 'Stored Password: $'
    msg_forgot_reset_prompt db 'Do you want to reset password? (Y/N): [ ]$'
    msg_forgot_reset db 'Enter New Password (min 8 chars): $'
    msg_forgot_success db 'Password reset successfully!$'
    
    msg_delete_confirm_prompt db 'Are you sure you want to delete? (Y/N): [ ]$'
    
    msg_attempts_left db 'Attempts remaining: $'
    msg_access_denied_try_again db 'Access Denied! Press key to retry...$'
    msg_access_denied db 'Access Denied! Locking out...$'
    msg_press_key db 'Press any key to continue...$'
    
    msg_welcome db 'Welcome, $'
    msg_dash_opt1 db '1. View Session Details$'
    msg_dash_opt2 db '2. Sign Out (Logout)$'
    
    msg_sess_user db 'Active User: $'
    msg_sess_status db 'Status: Authenticated (Session Active)$'
    
    msg_logout_msg db 'Clearing session and logging out...$'
    msg_exit db 'Exiting system... Goodbye!$'

.code
main proc
    ; Initialize segment registers
    mov ax, @data
    mov ds, ax
    mov es, ax

menu_loop:
    ; Clear screen to blue background
    call clear_screen
    
    ; Draw main menu window
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_title
    call draw_window
    
    ; Print Menu Items
    mov dh, 7
    mov dl, 16
    call set_cursor
    mov dx, offset msg_menu1
    mov ah, 09h
    int 21h
    
    mov dh, 8
    mov dl, 16
    call set_cursor
    mov dx, offset msg_menu2
    mov ah, 09h
    int 21h
    
    mov dh, 9
    mov dl, 16
    call set_cursor
    mov dx, offset msg_menu3
    mov ah, 09h
    int 21h
    
    mov dh, 10
    mov dl, 16
    call set_cursor
    mov dx, offset msg_menu4
    mov ah, 09h
    int 21h
    
    mov dh, 11
    mov dl, 16
    call set_cursor
    mov dx, offset msg_menu5
    mov ah, 09h
    int 21h
    
    mov dh, 13
    mov dl, 16
    call set_cursor
    mov dx, offset msg_prompt
    mov ah, 09h
    int 21h
    
    ; Position cursor inside brackets [ ]
    mov dh, 13
    mov dl, 40
    call set_cursor
    
    ; Read user option (no-echo)
    mov ah, 07h
    int 21h             ; AL = option key
    
    cmp al, '1'
    je do_signup
    cmp al, '2'
    je do_signin
    cmp al, '3'
    je do_forgot
    cmp al, '4'
    je do_delete
    cmp al, '5'
    je do_exit
    jmp menu_loop       ; Invalid input, repeat loop

do_signup:
    call screen_signup
    jmp menu_loop

do_signin:
    call screen_signin
    jmp menu_loop

do_forgot:
    call screen_forgot
    jmp menu_loop

do_delete:
    call screen_delete
    jmp menu_loop

do_exit:
    call screen_exit
    
    ; Exit program to DOS
    mov ah, 4Ch
    mov al, 00h
    int 21h
main endp

; ==========================================
; UI & SCREEN PROCEDURES
; ==========================================

; --- Clear Screen to Blue Background ---
clear_screen proc
    push ax
    push bx
    push cx
    push dx
    
    mov ah, 06h         ; Scroll up function
    mov al, 00h         ; Clear entire screen
    mov bh, 1Fh         ; 1 = Blue background, F = White text
    mov ch, 0           ; Upper left row
    mov cl, 0           ; Upper left col
    mov dh, 24          ; Lower right row
    mov dl, 79          ; Lower right col
    int 10h
    
    ; Reset cursor to top-left
    mov dh, 0
    mov dl, 0
    call set_cursor
    
    pop dx
    pop cx
    pop bx
    pop ax
    ret
clear_screen endp

; --- Set Cursor Position ---
; Inputs: DH = row, DL = col
set_cursor proc
    push ax
    push bx
    mov ah, 02h
    mov bh, 0           ; Active page
    int 10h
    pop bx
    pop ax
    ret
set_cursor endp

; --- Draw Bordered Window with Centered Title ---
; Inputs: win_t, win_l, win_w, win_h, SI = '$'-terminated title offset
draw_window proc
    push ax
    push bx
    push cx
    push dx
    push si

    ; 1. Draw top border row
    mov dh, win_t
    mov dl, win_l
    call set_cursor
    
    ; Print ╔
    mov ah, 02h
    mov dl, 201
    int 21h
    
    ; Print (win_w - 2) of ═
    xor cx, cx
    mov cl, win_w
    dec cx
    dec cx
draw_top_line:
    mov ah, 02h
    mov dl, 205
    int 21h
    loop draw_top_line
    
    ; Print ╗
    mov ah, 02h
    mov dl, 187
    int 21h

    ; 2. Draw middle rows with side borders
    mov al, win_t
    inc al              ; Start at Row T + 1
    mov ah, win_h
    dec ah
    dec ah              ; Number of middle rows = H - 2
    jz draw_bottom_row

draw_middle_loop:
    push ax
    
    ; Cursor to (current row, left col)
    mov dh, al
    mov dl, win_l
    call set_cursor
    
    ; Print left border ║
    mov ah, 02h
    mov dl, 186
    int 21h
    
    ; Print (win_w - 2) spaces inside
    xor cx, cx
    mov cl, win_w
    dec cx
    dec cx
draw_middle_spaces:
    mov ah, 02h
    mov dl, ' '
    int 21h
    loop draw_middle_spaces
    
    ; Print right border ║
    mov ah, 02h
    mov dl, 186
    int 21h
    
    pop ax
    inc al              ; Move to next row
    dec ah              ; Decrement rows counter
    jnz draw_middle_loop

draw_bottom_row:
    ; 3. Draw bottom border row
    ; Bottom row = win_t + win_h - 1
    mov al, win_t
    add al, win_h
    dec al
    mov dh, al
    mov dl, win_l
    call set_cursor
    
    ; Print ╚
    mov ah, 02h
    mov dl, 200
    int 21h
    
    ; Print (win_w - 2) of ═
    xor cx, cx
    mov cl, win_w
    dec cx
    dec cx
draw_bottom_line:
    mov ah, 02h
    mov dl, 205
    int 21h
    loop draw_bottom_line
    
    ; Print ╝
    mov ah, 02h
    mov dl, 188
    int 21h

    ; 4. Center and print title on the top border row
    cmp si, 0
    je draw_window_done

    ; Find length of title string
    push si
    xor cx, cx
count_title_len:
    lodsb
    cmp al, '$'
    je title_len_counted
    inc cx
    jmp count_title_len
title_len_counted:
    pop si

    ; Center column = win_l + (win_w - title_len) / 2
    mov al, win_w
    sub al, cl          ; AL = win_w - title_len
    shr al, 1           ; AL = (win_w - title_len) / 2
    add al, win_l       ; AL = center col
    
    mov dh, win_t
    mov dl, al
    call set_cursor
    
    ; Print title string
    mov dx, si
    mov ah, 09h
    int 21h

draw_window_done:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
draw_window endp

; --- Sign Up Screen ---
screen_signup proc
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_signup_title
    call draw_window
    
    ; Print username prompt
    mov dh, 8
    mov dl, 14
    call set_cursor
    mov dx, offset msg_user_prompt
    mov ah, 09h
    int 21h
    
    ; Print password prompt
    mov dh, 10
    mov dl, 14
    call set_cursor
    mov dx, offset msg_pass_prompt
    mov ah, 09h
    int 21h
    
    ; Read Username
    call clear_input_user
    mov dh, 8
    mov dl, 30
    call set_cursor
    mov al, 1           ; Normal echo
    mov cx, 20          ; Max length
    mov di, offset input_user
    call read_string    ; BX = actual length
    jc signup_back      ; Cancel if Esc pressed
    
    ; Check if username is empty
    cmp bx, 0
    je signup_empty_err
    
    ; Check if username already exists in file
    call read_file_to_buffer
    call find_user      ; CF = 0 if found
    jnc signup_exists_err
    
    ; Read Password
    call clear_input_pass
    mov dh, 10
    mov dl, 44
    call set_cursor
    mov al, 0           ; Masked echo (0)
    mov cx, 20          ; Max length
    mov di, offset input_pass
    call read_string    ; BX = actual length
    jc signup_back      ; Cancel if Esc pressed
    
    ; Validate password length (min 8 chars)
    cmp bx, 8
    jb signup_len_err
    
    ; Save new credentials
    call append_user_to_file
    
    ; Display success
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_success_signup
    mov ah, 09h
    int 21h
    jmp signup_end

signup_empty_err:
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_empty_user
    mov ah, 09h
    int 21h
    jmp signup_end

signup_exists_err:
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_user_exists
    mov ah, 09h
    int 21h
    jmp signup_end

signup_len_err:
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_pwd_len
    mov ah, 09h
    int 21h

signup_end:
    mov dh, 13
    mov dl, 14
    call set_cursor
    mov dx, offset msg_press_key
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
signup_back:
    ret
screen_signup endp

; --- Sign In Screen ---
screen_signin proc
    mov attempts_left, 3

signin_loop:
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_signin_title
    call draw_window
    
    ; Display remaining attempts
    mov dh, 7
    mov dl, 14
    call set_cursor
    mov dx, offset msg_attempts_left
    mov ah, 09h
    int 21h
    
    mov al, attempts_left
    add al, '0'
    mov dl, al
    mov ah, 02h
    int 21h
    
    ; Prompt Username
    mov dh, 9
    mov dl, 14
    call set_cursor
    mov dx, offset msg_user_prompt
    mov ah, 09h
    int 21h
    
    ; Prompt Password
    mov dh, 11
    mov dl, 14
    call set_cursor
    mov dx, offset msg_pass_prompt_simple
    mov ah, 09h
    int 21h
    
    ; Read Username
    call clear_input_user
    mov dh, 9
    mov dl, 30
    call set_cursor
    mov al, 1           ; Normal echo
    mov cx, 20
    mov di, offset input_user
    call read_string
    jc signin_back      ; Cancel if Esc pressed
    
    cmp bx, 0
    je signin_fail
    
    ; Read Password
    call clear_input_pass
    mov dh, 11
    mov dl, 30
    call set_cursor
    mov al, 0           ; Masked echo
    mov cx, 20
    mov di, offset input_pass
    call read_string
    jc signin_back      ; Cancel if Esc pressed
    
    ; Check user credentials
    call read_file_to_buffer
    call find_user      ; CF = 0 if found, SI = stored pass, BX = length
    jc signin_fail
    
    call compare_password ; CF = 0 if match
    jc signin_fail
    
    ; Login Successful! Store username in current_user
    mov si, offset input_user
    mov di, offset current_user
copy_user:
    mov al, [si]
    mov [di], al
    cmp al, 0
    je login_done
    inc si
    inc di
    jmp copy_user

login_done:
    call screen_dashboard
    ret

signin_fail:
    dec attempts_left
    jz signin_lockout
    
    ; Print access denied and retry
    mov dh, 13
    mov dl, 14
    call set_cursor
    mov dx, offset msg_access_denied_try_again
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
    jmp signin_loop

signin_lockout:
    mov dh, 13
    mov dl, 14
    call set_cursor
    mov dx, offset msg_access_denied
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
signin_back:
    ret
screen_signin endp

; --- Secure Dashboard Screen ---
screen_dashboard proc
dashboard_loop:
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_dash_title
    call draw_window
    
    ; Welcome Message
    mov dh, 7
    mov dl, 14
    call set_cursor
    mov dx, offset msg_welcome
    mov ah, 09h
    int 21h
    
    mov dx, offset current_user
    mov ah, 09h
    int 21h
    
    ; Show Menu Options
    mov dh, 9
    mov dl, 14
    call set_cursor
    mov dx, offset msg_dash_opt1
    mov ah, 09h
    int 21h
    
    mov dh, 10
    mov dl, 14
    call set_cursor
    mov dx, offset msg_dash_opt2
    mov ah, 09h
    int 21h
    
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_prompt
    mov ah, 09h
    int 21h
    
    ; Get option selection
    mov dh, 12
    mov dl, 38
    call set_cursor
    mov ah, 07h
    int 21h
    
    cmp al, '1'
    je view_session
    cmp al, '2'
    je run_logout
    jmp dashboard_loop

view_session:
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_session_title
    call draw_window
    
    mov dh, 7
    mov dl, 14
    call set_cursor
    mov dx, offset msg_sess_user
    mov ah, 09h
    int 21h
    
    mov dx, offset current_user
    mov ah, 09h
    int 21h
    
    mov dh, 9
    mov dl, 14
    call set_cursor
    mov dx, offset msg_sess_status
    mov ah, 09h
    int 21h
    
    mov dh, 11
    mov dl, 14
    call set_cursor
    mov dx, offset msg_press_key
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
    jmp dashboard_loop

run_logout:
    call screen_logout
    ret
screen_dashboard endp

; --- Logout Screen ---
screen_logout proc
    call clear_screen
    
    mov win_t, 8
    mov win_l, 15
    mov win_w, 50
    mov win_h, 8
    mov si, offset msg_logout_title
    call draw_window
    
    mov dh, 10
    mov dl, 18
    call set_cursor
    mov dx, offset msg_logout_msg
    mov ah, 09h
    int 21h
    
    ; Clear current user session data
    mov di, offset current_user
    mov cx, 51
    call clear_buffer
    
    mov dh, 12
    mov dl, 18
    call set_cursor
    mov dx, offset msg_press_key
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
    ret
screen_logout endp

; --- Forgot Password Screen ---
screen_forgot proc
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_forgot_title
    call draw_window
    
    ; Prompt Username
    mov dh, 7
    mov dl, 14
    call set_cursor
    mov dx, offset msg_user_prompt
    mov ah, 09h
    int 21h
    
    ; Read Username
    call clear_input_user
    mov dh, 7
    mov dl, 30
    call set_cursor
    mov al, 1           ; Normal echo
    mov cx, 20
    mov di, offset input_user
    call read_string
    jnc forgot_no_esc
    jmp forgot_back      ; Cancel if Esc pressed
forgot_no_esc:
    
    cmp bx, 0
    jne forgot_not_empty
    jmp forgot_end
forgot_not_empty:
    
    ; Find User
    call read_file_to_buffer
    call find_user      ; CF = 0 if found
    jnc forgot_found
    jmp forgot_err
forgot_found:
    
    ; Copy stored password to display buffer (BX = length, SI = offset)
    push si
    push di
    push cx
    mov di, offset temp_pass_display
    mov cx, bx
copy_pwd_d:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    loop copy_pwd_d
    mov byte ptr [di], '$' ; Terminate for DOS printing
    pop cx
    pop di
    pop si
    
    ; Show password
    mov dh, 9
    mov dl, 14
    call set_cursor
    mov dx, offset msg_forgot_display
    mov ah, 09h
    int 21h
    
    mov dx, offset temp_pass_display
    mov ah, 09h
    int 21h
    
    ; Ask to reset password
    mov dh, 11
    mov dl, 14
    call set_cursor
    mov dx, offset msg_forgot_reset_prompt
    mov ah, 09h
    int 21h
    
    ; Position cursor in [ ]
    mov dh, 11
    mov dl, 53
    call set_cursor
    mov ah, 07h
    int 21h             ; AL = choice
    
    cmp al, 'Y'
    je reset_pass
    cmp al, 'y'
    je reset_pass
    jmp forgot_end

reset_pass:
    call clear_screen
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_forgot_title
    call draw_window
    
    ; Prompt for new password
    mov dh, 8
    mov dl, 14
    call set_cursor
    mov dx, offset msg_forgot_reset
    mov ah, 09h
    int 21h
    
    ; Read new password (masked)
    call clear_input_pass
    mov dh, 10
    mov dl, 14
    call set_cursor
    mov al, 0           ; Masked echo
    mov cx, 20
    mov di, offset input_pass
    call read_string
    jc forgot_back      ; Cancel if Esc pressed
    
    ; Validate length
    cmp bx, 8
    jb reset_err_len
    
    ; Rewrite file with new password
    mov update_mode, 1  ; Update/Reset mode
    call rewrite_file_with_modification
    
    ; Display success
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_forgot_success
    mov ah, 09h
    int 21h
    jmp forgot_end

reset_err_len:
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_pwd_len
    mov ah, 09h
    int 21h
    jmp forgot_end

forgot_err:
    mov dh, 9
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_user_not_found
    mov ah, 09h
    int 21h

forgot_end:
    mov dh, 13
    mov dl, 14
    call set_cursor
    mov dx, offset msg_press_key
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
forgot_back:
    ret
screen_forgot endp

; --- Delete Account Screen ---
screen_delete proc
    call clear_screen
    
    mov win_t, 5
    mov win_l, 10
    mov win_w, 60
    mov win_h, 14
    mov si, offset msg_delete_title
    call draw_window
    
    ; Prompt Username
    mov dh, 8
    mov dl, 14
    call set_cursor
    mov dx, offset msg_user_prompt
    mov ah, 09h
    int 21h
    
    ; Prompt Password
    mov dh, 10
    mov dl, 14
    call set_cursor
    mov dx, offset msg_pass_prompt_simple
    mov ah, 09h
    int 21h
    
    ; Read Username
    call clear_input_user
    mov dh, 8
    mov dl, 30
    call set_cursor
    mov al, 1           ; Normal echo
    mov cx, 20
    mov di, offset input_user
    call read_string
    jnc delete_no_esc1
    jmp delete_back      ; Cancel if Esc pressed
delete_no_esc1:
    
    cmp bx, 0
    jne delete_not_empty
    jmp delete_end
delete_not_empty:
    
    ; Read Password
    call clear_input_pass
    mov dh, 10
    mov dl, 30
    call set_cursor
    mov al, 0           ; Masked echo
    mov cx, 20
    mov di, offset input_pass
    call read_string
    jc delete_back      ; Cancel if Esc pressed
    
    ; Verify Credentials
    call read_file_to_buffer
    call find_user      ; CF = 0 if found
    jc delete_err_auth
    
    call compare_password ; CF = 0 if match
    jc delete_err_auth
    
    ; Confirm deletion
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_delete_confirm_prompt
    mov ah, 09h
    int 21h
    
    ; Position cursor inside brackets [ ]
    mov dh, 12
    mov dl, 55
    call set_cursor
    mov ah, 07h
    int 21h
    
    cmp al, 'Y'
    je delete_confirmed
    cmp al, 'y'
    je delete_confirmed
    jmp delete_end

delete_confirmed:
    mov update_mode, 0  ; Delete mode
    call rewrite_file_with_modification
    
    ; Print Success Message
    mov dh, 12
    mov dl, 14
    call set_cursor
    ; Overwrite confirmation prompt line with spaces first to clear it
    mov cx, 40
clear_confirm_line:
    mov ah, 02h
    mov dl, ' '
    int 21h
    loop clear_confirm_line
    
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_success_delete
    mov ah, 09h
    int 21h
    jmp delete_end

delete_err_auth:
    mov dh, 12
    mov dl, 14
    call set_cursor
    mov dx, offset msg_err_wrong_pass
    mov ah, 09h
    int 21h

delete_end:
    mov dh, 13
    mov dl, 14
    call set_cursor
    mov dx, offset msg_press_key
    mov ah, 09h
    int 21h
    
    mov ah, 07h
    int 21h
delete_back:
    ret
screen_delete endp

; --- Exit Screen ---
screen_exit proc
    call clear_screen
    
    mov win_t, 8
    mov win_l, 20
    mov win_w, 40
    mov win_h, 8
    mov si, offset msg_exit_title
    call draw_window
    
    mov dh, 11
    mov dl, 24
    call set_cursor
    mov dx, offset msg_exit
    mov ah, 09h
    int 21h
    
    ; Restore original standard DOS screen color (Black background, Light Gray text)
    mov ah, 06h
    mov al, 00h
    mov bh, 07h         ; 0 = Black, 7 = Light Gray
    mov ch, 0
    mov cl, 0
    mov dh, 24
    mov dl, 79
    int 10h
    
    ; Reset cursor to top-left
    mov dh, 0
    mov dl, 0
    call set_cursor
    
    ret
screen_exit endp

; ==========================================
; STRING & INPUT PROCEDURES
; ==========================================

; --- Read Keyboard Input ---
; Inputs:
;   DI = buffer destination address
;   CX = max characters to read
;   AL = echo mode (0 = masked '*', 1 = normal echo)
; Outputs:
;   BX = length of string read (destination buffer is null-terminated)
read_string proc
    push ax
    push cx
    push dx
    push si
    
    mov si, di          ; SI = buffer pointer
    mov dx, cx          ; DX = max length
    xor bx, bx          ; BX = current length
    mov ah, al          ; AH = echo mode

read_char_loop:
    push ax             ; Save echo mode
    mov ah, 07h         ; Keyboard input without echo
    int 21h             ; AL = input char
    pop dx              ; DL = echo mode
    mov ah, dl          ; Restore AH = echo mode

    ; Check for Escape key
    cmp al, 1Bh
    je read_escape_pressed

    ; Check for Enter key (Carriage Return)
    cmp al, 0Dh
    je read_string_done

    ; Check for Backspace key
    cmp al, 08h
    je read_backspace

    ; If max length reached, ignore input
    cmp bx, cx
    jae read_char_loop

    ; Store in buffer
    mov [di], al
    inc di
    inc bx

    ; Echo check
    cmp ah, 1
    je echo_char
    mov dl, '*'
    jmp do_char_echo

echo_char:
    mov dl, al

do_char_echo:
    push ax
    mov ah, 02h
    int 21h
    pop ax
    jmp read_char_loop

read_backspace:
    cmp bx, 0
    je read_char_loop   ; Nothing to backspace
    
    dec di
    dec bx
    
    ; Erase from screen: print Backspace, Space, Backspace
    push ax
    mov ah, 02h
    mov dl, 08h
    int 21h
    mov dl, ' '
    int 21h
    mov dl, 08h
    int 21h
    pop ax
    jmp read_char_loop

read_string_done:
    ; Null-terminate string at current pointer
    mov byte ptr [di], 0
    
    ; Print newline
    push ax
    mov ah, 02h
    mov dl, 0Dh
    int 21h
    mov dl, 0Ah
    int 21h
    pop ax
    
    pop si
    pop dx
    pop cx
    pop ax
    clc                 ; Clear carry (success)
    ret

read_escape_pressed:
    pop si
    pop dx
    pop cx
    pop ax
    stc                 ; Set carry (escape/cancel)
    ret
read_string endp

; --- Clear a Buffer with Nulls ---
; Inputs: DI = buffer start, CX = buffer size
clear_buffer proc
    push ax
    push cx
    push di
    
    mov al, 0
rep stosb               ; Fills ES:DI with AL, CX times
    
    pop di
    pop cx
    pop ax
    ret
clear_buffer endp

; Helpers to clear specific input buffers
clear_input_user proc
    push di
    push cx
    mov di, offset input_user
    mov cx, 51
    call clear_buffer
    pop cx
    pop di
    ret
clear_input_user endp

; Clear input password
clear_input_pass proc
    push di
    push cx
    mov di, offset input_pass
    mov cx, 51
    call clear_buffer
    pop cx
    pop di
    ret
clear_input_pass endp

; ==========================================
; FILE HANDLING PROCEDURES
; ==========================================

; --- Open/Create and Read user.txt into file_buffer ---
; Outputs: file_size = bytes read, CF = 0 (success) or 1 (error)
read_file_to_buffer proc
    push ax
    push bx
    push cx
    push dx

    ; Open existing file (AL = 0: read-only)
    mov ah, 3Dh
    mov al, 0
    mov dx, offset filename
    int 21h
    jnc file_open_success

    ; Check if error is 'File not found' (AX = 2)
    cmp ax, 2
    jne read_file_error ; Other file error

    ; File does not exist, create it (AH = 3Ch)
    mov ah, 3Ch
    mov cx, 0           ; Normal attributes
    mov dx, offset filename
    int 21h
    jc read_file_error  ; Error creating file
    
    ; Close new empty file
    mov bx, ax
    mov ah, 3Eh
    int 21h

    ; Re-open file for reading
    mov ah, 3Dh
    mov al, 0
    mov dx, offset filename
    int 21h
    jc read_file_error

file_open_success:
    mov [file_handle], ax
    mov bx, ax

    ; Read file into buffer
    mov ah, 3Fh
    mov cx, 2048        ; Max bytes to read
    mov dx, offset file_buffer
    int 21h
    jc read_file_close_err

    mov [file_size], ax ; AX = actual bytes read
    
    ; Null-terminate buffer at EOF
    mov bx, offset file_buffer
    add bx, ax
    mov byte ptr [bx], 0

    ; Close file handle
    mov bx, [file_handle]
    mov ah, 3Eh
    int 21h

    clc                 ; Clear carry (success)
    jmp read_file_exit

read_file_close_err:
    mov bx, [file_handle]
    mov ah, 3Eh
    int 21h

read_file_error:
    mov [file_size], 0
    stc                 ; Set carry (error)

read_file_exit:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
read_file_to_buffer endp

; --- Append User to user.txt ---
append_user_to_file proc
    push ax
    push bx
    push cx
    push dx

    ; Open existing file (AL = 2: read-write)
    mov ah, 3Dh
    mov al, 2
    mov dx, offset filename
    int 21h
    jnc append_open_success

    ; If opening failed (e.g. file not found), create it (AH = 3Ch)
    mov ah, 3Ch
    mov cx, 0           ; Normal attributes
    mov dx, offset filename
    int 21h
    jc append_exit      ; If still fails, exit

append_open_success:
    mov [file_handle], ax
    mov bx, ax

    ; Seek to end of file (AL = 2, CX:DX = 0)
    mov ah, 42h
    mov al, 2
    xor cx, cx
    xor dx, dx
    int 21h
    jc append_close

    ; Write Username
    mov dx, offset input_user
    call write_str_to_file

    ; Write Separator ':'
    push bx
    mov dx, offset colon_str
    mov ah, 40h
    mov cx, 1
    int 21h
    pop bx

    ; Write Password
    mov dx, offset input_pass
    call write_str_to_file

    ; Write Line Endings (\r\n)
    push bx
    mov dx, offset newline_str
    mov ah, 40h
    mov cx, 2
    int 21h
    pop bx

append_close:
    mov bx, [file_handle]
    mov ah, 3Eh
    int 21h

append_exit:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
append_user_to_file endp

; --- Write Null-terminated String to File ---
; Inputs: BX = file handle, DX = string offset
write_str_to_file proc
    push ax
    push cx
    push di
    push dx

    mov di, dx
    xor cx, cx          ; CX will count chars
count_write_chars:
    mov al, [di]
    cmp al, 0
    je write_chars_done
    inc di
    inc cx
    jmp count_write_chars

write_chars_done:
    cmp cx, 0
    je write_str_exit

    ; Write to file
    mov ah, 40h
    ; BX is file handle
    ; CX is count
    ; DX is buffer pointer
    int 21h

write_str_exit:
    pop dx
    pop di
    pop cx
    pop ax
    ret
write_str_to_file endp

; --- Scan Buffer for Username ---
; Inputs:
;   input_user = null-terminated username
;   file_buffer = file content buffer
;   file_size = current size
; Outputs:
;   CF = 0 (found):
;     SI = pointer to beginning of password in file_buffer
;     BX = password length (up to CR or LF)
;   CF = 1 (not found)
find_user proc
    push ax
    push cx
    push dx
    push di

    mov cx, file_size
    cmp cx, 0
    je user_not_found_err

    mov si, offset file_buffer
    mov dx, offset file_buffer
    add dx, cx          ; DX = limit pointer (EOF)

line_scan_loop:
    cmp si, dx
    jae user_not_found_err

    mov di, offset input_user

char_compare_loop:
    mov al, [di]
    cmp al, 0
    je check_separator  ; End of input_user, verify separator in file

    cmp si, dx
    jae user_not_found_err

    mov ah, [si]
    cmp al, ah
    jne skip_current_line

    inc di
    inc si
    jmp char_compare_loop

check_separator:
    cmp si, dx
    jae user_not_found_err
    
    mov al, [si]
    cmp al, ':'
    je user_matched

    ; Fall through to skip current line (username prefix matched but not exact)

skip_current_line:
    ; Scan forward to the end of the line (newline character 0Ah)
scan_for_lf:
    cmp si, dx
    jae user_not_found_err
    mov al, [si]
    inc si
    cmp al, 0Ah
    jne scan_for_lf
    jmp line_scan_loop  ; SI points to start of next line

user_matched:
    inc si              ; Skip ':' to point to password start
    mov di, si          ; Save password offset
    xor bx, bx          ; Password length counter

scan_pass_end:
    cmp si, dx
    jae pass_scanned_done
    mov al, [si]
    cmp al, 0Dh
    je pass_scanned_done
    cmp al, 0Ah
    je pass_scanned_done
    inc si
    inc bx
    jmp scan_pass_end

pass_scanned_done:
    mov si, di          ; SI = start of password
    clc                 ; Clear carry flag (found)
    jmp find_user_exit

user_not_found_err:
    stc                 ; Set carry flag (not found)

find_user_exit:
    pop di
    pop dx
    pop cx
    pop ax
    ret
find_user endp

; --- Compare Entered Password with Stored Password ---
; Inputs:
;   SI = pointer to stored password in file_buffer
;   BX = length of stored password
;   input_pass = null-terminated typed password
; Outputs:
;   CF = 0 (match), CF = 1 (mismatch)
compare_password proc
    push ax
    push cx
    push di
    push si

    ; Find length of input_pass
    mov di, offset input_pass
    xor cx, cx
count_input_pwd_len:
    mov al, [di]
    cmp al, 0
    je input_pwd_counted
    inc di
    inc cx
    jmp count_input_pwd_len

input_pwd_counted:
    ; Length check
    cmp cx, bx
    jne password_mismatch

    ; Compare contents
    mov di, offset input_pass
    mov cx, bx

compare_pwd_chars:
    mov al, [di]
    mov ah, [si]
    cmp al, ah
    jne password_mismatch
    inc di
    inc si
    loop compare_pwd_chars

    clc                 ; Match
    jmp compare_pwd_exit

password_mismatch:
    stc                 ; Mismatch

compare_pwd_exit:
    pop si
    pop di
    pop cx
    pop ax
    ret
compare_password endp

; --- Rewrite user.txt Modifying or Deleting input_user ---
; Inputs:
;   input_user = target username
;   input_pass = new password (if update_mode = 1)
;   update_mode = 0 (delete), 1 (update password)
rewrite_file_with_modification proc
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    ; Ensure we have the latest data
    call read_file_to_buffer

    mov si, offset file_buffer
    mov di, offset temp_buffer
    mov cx, file_size
    mov dx, si
    add dx, cx          ; DX = limit (EOF)

rewrite_loop:
    cmp si, dx
    jb rewrite_continue
    jmp rewrite_done_loop
rewrite_continue:

    mov bx, si          ; BX = start of current line

    ; Find username length in this line (up to ':')
    xor cx, cx
find_colon_limit:
    mov ax, si
    add ax, cx
    cmp ax, dx
    jae end_line_reached

    ; Check char at (si + cx)
    push si
    add si, cx
    mov al, [si]
    pop si

    cmp al, ':'
    je colon_found_limit
    cmp al, 0Dh
    je end_line_reached
    cmp al, 0Ah
    je end_line_reached
    inc cx
    jmp find_colon_limit

end_line_reached:
    jmp copy_line_direct

colon_found_limit:
    ; Username length in file is in CX
    ; Get length of input_user (target)
    push di
    mov di, offset input_user
    push dx
    xor dx, dx
count_target_len:
    mov al, [di]
    cmp al, 0
    je target_len_counted
    inc di
    inc dx
    jmp count_target_len
target_len_counted:
    mov ax, dx          ; AX = target length
    pop dx
    pop di

    cmp ax, cx          ; Compare target len with file username len
    jne copy_line_direct

    ; Compare characters
    push si
    push di             ; Save write pointer of temp_buffer
    mov di, offset input_user
compare_mod_chars:
    cmp cx, 0
    je target_user_found
    
    mov al, [di]
    mov ah, [si]
    cmp al, ah
    jne mod_mismatch
    inc di
    inc si
    dec cx
    jmp compare_mod_chars

mod_mismatch:
    pop di              ; Restore write pointer of temp_buffer
    pop si              ; Restore si to start of line
    jmp copy_line_direct

target_user_found:
    pop di              ; Restore write pointer of temp_buffer
    pop si              ; Restore si to start of line
    ; Match found!
    cmp update_mode, 1
    je execute_update

    ; If delete, do not copy anything, skip source line
    jmp skip_source_record

execute_update:
    ; Copy username (input_user)
    mov si, offset input_user
copy_user_mod:
    mov al, [si]
    cmp al, 0
    je copy_user_mod_done
    mov [di], al
    inc di
    inc si
    jmp copy_user_mod
copy_user_mod_done:

    ; Copy separator ':'
    mov byte ptr [di], ':'
    inc di

    ; Copy new password (input_pass)
    mov si, offset input_pass
copy_pass_mod:
    mov al, [si]
    cmp al, 0
    je copy_pass_mod_done
    mov [di], al
    inc di
    inc si
    jmp copy_pass_mod
copy_pass_mod_done:

    ; Copy newline
    mov byte ptr [di], 0Dh
    inc di
    mov byte ptr [di], 0Ah
    inc di

skip_source_record:
    ; Advance source pointer to start of next line
    mov si, bx
skip_source_to_lf:
    cmp si, dx
    jae skip_source_done
    mov al, [si]
    inc si
    cmp al, 0Ah
    jne skip_source_to_lf
skip_source_done:
    jmp rewrite_loop

copy_line_direct:
    ; Copy line from BX to next 0Ah (or EOF)
copy_direct_char:
    cmp bx, dx
    jae copy_direct_done
    mov al, [bx]
    mov [di], al
    inc di
    inc bx
    cmp al, 0Ah
    je copy_direct_done
    jmp copy_direct_char
copy_direct_done:
    mov si, bx          ; Set SI to start of next line
    jmp rewrite_loop

rewrite_done_loop:
    ; Overwrite file with temp_buffer contents
    mov ah, 3Ch
    mov cx, 0           ; Normal
    mov dx, offset filename
    int 21h
    jc rewrite_exit
    mov [file_handle], ax
    mov bx, ax

    ; Write bytes (DI - offset temp_buffer)
    mov cx, di
    sub cx, offset temp_buffer
    cmp cx, 0
    je close_rewrite_file

    mov ah, 40h
    mov dx, offset temp_buffer
    int 21h

close_rewrite_file:
    mov bx, [file_handle]
    mov ah, 3Eh
    int 21h

rewrite_exit:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
rewrite_file_with_modification endp

end main
