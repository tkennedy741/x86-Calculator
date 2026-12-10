
## Calculator built with x86 in NASM

The goal of this project learning to read and write assembly code. With this I was able to gain a fundamental understanding of how data moves through the processor, how int 0x80 can be used to make system calls, how data can be stored in random access memory via the stack and more.

To start, I created a section directive called .data to create addresses containing strings I'll use throughout the program.

```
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
  
```

The first is 
```
comp db "0"
```
This creates an address called comp that used 'db' to allocate 1 byte for each item on the list.
However when moving to strings, each item on the list refers to each character on the string, take the next address for example:
```
prompt db "First number:"
```

Even though the string contains more than 8 bytes, db allocates a byte for each character. 
Now that the address is created, we can use this later as a variable.
However, later when when this string needs to be printed to the console, we'll need to know how many bytes to write.
We can figure this out ahead of time with this:
```
prompt_len equ $ - prompt
```

$ can be thought of here as the assemblers's cursor, since the last thing we did was store the end of the string in the address, the cursor is now immediately after the character ':'. equ here subtracts the current location of the cursor by the starting location of the address, resulting in the number of bytes that are in prompt.
With this we've stored the strings we'll need for the rest of the program.

Here, the program sees the entry label _start: where our program begins execution.

Now since we'll be taking user input and making calculations for it, we'll store this data into the stack so that it can be stored in random access memory to be used later. The first thing we need to do is give ourselves buffer space on the stack.
We can do this with:
```
_start:
  sub esp, 32
```
esp is our pointer location on the stack, with this we our giving ourselves 32 bytes worth of space for storing data. By default, each piece of data added to the stack takes up 4 bytes of space. If we try to put more than 4 bytes of data into any one location on the stack, the data will leak into the next block on the stack.

This is a good place to talk about pointers, we have 2 different pointers we'll need to keep track of. The runtime pointer that points to where the program is currently executing code, and the stack pointer that tracks the location of data stored into it.

Next we move into the main loop of the program, since the program saw _start: in the last section, the pointer continues down into the next code block. _restart:

Since this is a calculator, first and foremost we'll need the user to input the first number of the calculation. The program begins by asking the user to input a number.

```
.restart:
	mov ecx, prompt
	mov edx, prompt_len
	call writeprompt
```
Here, I call a function called writeprompt, this function is written at the bottom of the program so it can be referred to without the pointer running into it.
```
writeprompt:
	mov eax, 4 ; sys_write
	mov ebx, 1 ; stdout
	; ecx and edx already hold args
	int 0x80
	ret
```
In order to print to the console, we use the system interrupt 0x80 which tells our program to use the kernel to execute our instructions. The values added into the register are interpreted by what system interrupt we used. For system calls:
we move the value 4 into eax to tell the kernel to use sys_write
we move the value 1 into ebx to tell the kernel to use stdout and print it to the console
ecx must contain the data to write, and edx must contain how many bytes to write.
Jumping back to the .restart, we've already stored the address prompt into ecx for what bytes to write, and moved the number of bytes to write into edx. These values remain in the register as call jumps the pointer to the function. So when the system interrupt hits, it has all the information it needs to print out the string "Choose a number:"
we then use 'ret' to return back the where the pointer was following the function call. After ret, the programs moves onto the next instruction.

We'll then use another system call to take user input, instead of using eax, 4 for writing to the console, we use 3 for sys_read to read data.

```
	; takes first number
	mov eax, 3 ; sys_read
	mov ebx, 0 ; stdin
	mov ecx, esp
	mov edx, 32
	int 0x80
```
"mov eax, 3" moves the value 3 into eax to tell the kernel to read
"mov ebx, 0" tells it to read stdin, or the data inputted into the console by the user
ecx here is to tell the kernel where to write the inputted data, we have already allocated 32 bytes to our stack with esp, so we can mov esp into ecx to tell it to write the data to the top of the stack. 
edx is used to tell the kernel the maximum amount of data it is allowed to write. 
Once we pass the system interrupt, the first number is successfully placed into memory
However it's important to note that the data added to the stack is not currently a number, but a string of a number. In order to do math with it, it needs to be converted into an actual number.

Looking at the next block, we use the general purpose registries esi and edi as they're not being used by the system interrupt for specific instructions. For our purposes, they're just another register to store data in.
```
	xor esi, esi
	mov ecx, esp
	call parsenum
	mov edi, esi
```
The general purpose register esi may have garbage data in it from prior use, so we clean it out by using xor to set it to 0
xor is a bitwise exclusive OR, if the two passed values were different esi would hold 1, but since it's comparing to itself, the result is 0.
We then move it's current location on the stack into ecx with "mov ecx, esp"
And now, in order to convert the string of the first number into an actual number, we call the function parsenum.
```
parsenum:
	movzx edx, byte [ecx]
	cmp dl, '0'
	jb .done
	cmp dl, '9'
	ja .done

	sub dl, '0' ; subtract 0 trick, turns into actual number
	imul esi, esi, 10 ; esi=esi*10 or 0*10=0
	add esi, edx ; esi=0 + 7
	inc ecx ; moves pointer to next byte (moves to 3 in 73)
	call parsenum
.done:
	ret
```
The parsenum function is a basic loop that moves through each byte of the string. Since we moved the stack pointer location into ecx in the previous instruction. With "movzx edx, byte [ecx]" We move the first byte of ecx into edx

Looking at the next block of code, something to keep in mind is that when the user inputted the first number, they hit enter on their keyboard and added a newline value to the data. We can use this newline to signal the end of the data we need.
Taking the example 73, the data in the stack is actually "73"0x0a (the hex value for newline)
We've moved the first byte, 7 into edx and "cmp dl, '0'" and "cmp dl, '9'" to check for the new line, since 7 does not fill either of these conditions, it moves to the next code block.
The byte "7" is read by the assembler as it's ascii value 55, the ascii value of 0 is 48. So we can subtract by 0 to get the number we want. (55-48=7)
We do this with "sub dl, '0'"
We use "imul esi, esi 10" to store the value into esi. imul uses the first esi to tell us where to store the resulting number, the second esi tells us to multiply the current value of esi (which was xor'd to 0) by 10, so on the first pass esi still contains 0, but this will be relevent on the second pass.
We then add the current byte of edx to esi, which is 0+7=7. esi now contains just the byte 7
We then use "inc ecx" to move the pointer to the next byte of the string. 
We call parsenum again to recursivelly trigger the function again, and since we incremented 1 to ecx, edx now stores the byte of ecx+1, or the next value in our string. In this case 3.
We then make our comparisons again and since we've not reached the end of the string, the pointer makes it to "imul esi, esi, 10" again
This time, since 7 is already in esi. We multiple the 7 by 10 to result in 70.
We do this so when we get to the next line, we can add the current byte of edx, 3, to esi. 70+3=73. esi now contains our first number 73 as an integer and not as a string. 
"inc ecx" passes again and moves to the next byte of string, which is now the 0x0a newline. This newline value matches our conditional and the program then jumps the label .done: where we finally call "ret" to return the pointer back to where the parsenum function was originally called in .restart:
```
	xor esi, esi
	mov ecx, esp
	call parsenum
	mov edi, esi
```
after parsenum finishes, we store the value of esi, 73, into edi, the other general purpose registry. This allows us to use esi again when we get to our second number.
