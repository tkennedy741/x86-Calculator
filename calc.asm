section .data
	comp db "0"
	prompt db "First number:"
	prompt_len equ $ - prompt

	calc db "Choose: 1) Add 2) Sub 3) Mul 4) Div", 0x0a
	calc_len equ $ - calc

	prompt2 db "Second number:"
	prompt2_len equ $ - prompt2

	err db "Operation not available:"
	err_len equ $ - err

	res_msg db "Result:"
	res_msg_len equ $ - res_msg
section .bss
	name_buf resb 32
	bytes_read resd 1

section .text
	global _start
_start:
	sub esp, 32

.restart:

	mov ecx, prompt
	mov edx, prompt_len
	call writeprompt

	; takes first number
	mov eax, 3 ; sys_read
	mov ebx, 0 ; stdin
	mov ecx, esp
	mov edx, 32
	int 0x80

	xor esi, esi
	mov ecx, esp
	call parsenum
	mov edi, esi

	; print operation prompt
	mov ecx, calc
	mov edx , calc_len
	call writeprompt

	; read operation choice
	mov eax, 3
	mov ebx, 0
	mov ecx, esp
	mov edx, 32
	int 0x80


	mov al, [esp]
	mov [comp], al
	cmp al, '1'
	je .do_comp
	cmp al, '2'
	je .do_comp
	cmp al, '3'
	je .do_comp
	cmp al, '4'
	je .do_comp
	; anything other than 1-4 starts over


	mov ecx, err
	mov edx, err_len
	call writeprompt

	jmp .restart



.do_comp:
	mov ecx, prompt2
	mov edx, prompt2_len
	call writeprompt

	mov eax, 3
	mov ebx, 0
	mov ecx, esp
	mov edx, 32
	int 0x80

	xor esi, esi
	mov ecx, esp
	call parsenum

	mov ebx, esi
	mov esi, edi

	cmp byte [comp], "1"
	je .add
	cmp byte [comp], "2"
	je .sub
	cmp byte [comp], "3"
	je .mul
	cmp byte [comp], "4"
	je .div
	jmp .print_results

.add:
	add esi, ebx
	jmp .print_results
.sub:
	sub esi, ebx
	jmp .print_results
.mul:
	mov eax, ebx
	mul esi
	mov esi, eax
	jmp .print_results
.div:
	xor edx, edx
	mov eax, esi
	div ebx

	mov esi, eax
	push ebx
	push edx
	jmp .print_div_results

.print_div_results:
	mov ecx, res_msg
	mov edx, res_msg_len
	call writeprompt

	; restore remainder and divisor after sys_write
	pop eax
	pop ebx

	; calculate hundredths
	imul eax, eax, 100
	xor edx, edx
	div ebx ; eax = hundreths

	lea ecx, [esp+31]
	mov byte [ecx], 10 ; add newline
	mov ebx, 10 ; set divisor to 10 for .to_ascii

	; write hundreths
	xor edx, edx
	div ebx ; edx = hundreths digit
	add dl, '0'
	dec ecx
	mov [ecx], dl

	; write tenths
	xor edx, edx
	div ebx ; edx = tenths digit
	add dl, '0'
	dec ecx
	mov [ecx],dl

	; write decimal point
	dec ecx
	mov byte [ecx], '.'

	; move whole number into eax for .to_ascii to finish
	mov eax, esi
	jmp .to_ascii
.print_results:
	mov ecx, res_msg
	mov edx, res_msg_len
	call writeprompt

	; convert to ascii
	mov eax, esi
	lea ecx, [esp+31] ; point to last byte of 32 bit buffer
	mov byte [ecx], 10 ; adds a newline to the end
	mov ebx, 10 ; we divide by 10 to parse numbers

; by dividing each byte by 10 iteratively, the remainder is the peeled off number
; remainder of 472/10 is 2 (47.2)
; remainder of 47/10 is 7 (4.7)
; remainder of 4/10 is 4 (0.4)
.to_ascii:
	dec ecx ; step backward by 1 byte in the buffer
	xor edx, edx ; clear edx before dividing
	div ebx ; div eax by 10 (reminder div always divides eax by given value (ebx=10))
	add dl, '0'
	mov [ecx], dl

	; is eax 0 yet, if not keep dividing
	test eax, eax
	jnz .to_ascii

	; print the converted result string starting at ecx
	lea edx, [esp + 32] ; end of buffer
	sub edx, ecx ; gets exact character length
	mov eax, 4
	mov ebx, 1
	int 0x80

.exit:
	; release all 32 bytes off the stack
	add esp, 32
	mov eax, 1
	xor ebx, ebx
	int 0x80

writeprompt:
	mov eax, 4 ; sys_write
	mov ebx, 1 ; stdout
	; ecx and edx already hold args
	int 0x80
	ret

parsenum:

	movzx edx, byte [ecx]
	cmp dl, '0'
	jb .done
	cmp dl, '9'
	ja .done

	sub dl, '0' ; subtract 0 trick, turns into actual number
	imul esi, esi, 10 ; esi=esi*10 or 0*10=0
	add esi, edx ; esi=0 + 7 (eax set to 7 this pass)
	inc ecx ; moves pointer to next byte (moves to 3 in 73)
	call parsenum
.done:
	ret
