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
	; prints prompt
	mov eax, 4 ; sys_write
	mov ebx, 1 ; stdout
	mov ecx, prompt
	mov edx, prompt_len
	int 0x80

	; takes first number
	mov eax, 3 ; sys_read
	mov ebx, 0 ; stdin
	mov ecx, esp
	mov edx, 32
	int 0x80

	xor esi, esi
	mov ecx, esp

.parse_num1:
	; reads one byte at a time, so 73 gets passed twice, once for 7 and once for 3
	movzx eax, byte [ecx] ; puts first number into eax
	cmp al, '0'
	jb .done_num1
	cmp al, '9'
	ja .done_num1

	sub al, '0' ; subtract 0 trick, turns into actual number
	imul esi, esi, 10 ; esi=esi*10 or 0*10=0
	add esi, eax ; esi=0 + 7 (eax set to 7 this pass)
	inc ecx ; moves pointer to next byte (moves to 3 in 73)
	jmp .parse_num1
.done_num1:
	; print operation prompt
	mov eax, 4
	mov ebx, 1
	mov ecx, calc
	mov edx , calc_len
	int 0x80

	; read operation choice
	mov eax, 3
	mov ebx, 0
	mov ecx, esp
	mov edx, 32
	int 0x80

	movzx edi, byte [esp]
	mov [comp], edi ; update comp address with decision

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
	; anything other than 1 or 2 starts over

	mov eax, 4
	mov ebx, 1
	mov ecx, err
	mov edx, err_len
	int 0x80

	jmp .restart

.do_comp:
	mov eax, 4
	mov ebx, 1
	mov ecx, prompt2
	mov edx, prompt2_len
	int 0x80

	mov eax, 3
	mov ebx, 0
	mov ecx, esp
	mov edx, 32
	int 0x80

	xor ebx, ebx
	mov ecx, esp
	jmp .parse_num2

.parse_num2: ; review parse_num1 for notes
	movzx eax, byte [ecx]
	cmp al, '0'
	jb .done_num2
	cmp al, '9'
	ja .done_num2

	sub al, '0'
	imul ebx, ebx, 10
	add ebx, eax
	inc ecx
	jmp .parse_num2
.done_num2:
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
	mov eax, 4
	mov ebx, 1
	mov ecx, res_msg
	mov edx, res_msg_len
	int 0x80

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
	mov eax, 4
	mov ebx, 1
	mov ecx, res_msg
	mov edx, res_msg_len
	int 0x80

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
