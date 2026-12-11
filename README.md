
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
Now that the address is created, we can use this later as a variable of sorts.

However, later when when this string needs to be printed to the console, we'll need to know how many bytes to write.  
We can figure this out ahead of time with this:  
```
prompt_len equ $ - prompt
```

$ can be thought of here as the assemblers's cursor, or the current assembly location since the last thing we did was store the end of the string in the address, the cursor is now immediately after the character ':'. This command can be read as prompt_len = current cursor position - address location of prompt.  

With this we've stored the strings we'll need for the rest of the program.  


Next, the program sees the entry label _start: where our program begins execution.  

Now since we'll be taking user input and making calculations for it, we'll store this data into the stack so that it can be stored in random access memory to be used later. The first thing we need to do is give ourselves buffer space on the stack.  
We can do this with:  
```
_start:
  sub esp, 32
```
esp is called the stack pointer register, it is a register just like eax, however it uniquely contains the memory address of the stack's pointer. The stack is a LIFO (Last in, first out) data structure that allows us to store data in a less volatile region of memory, RAM. The stack grows downward, meaning lower memory addresses are used as more space is allocated. So by subtracting 32 from esp we allocate 32 bytes of a region space on our RAM dedicated to temporarily holding our data.  

This is a good place to talk about pointers, we have 2 different pointers we'll need to keep track of. The instruction pointer that moves through each instruction during runtime, and esp, the stack pointer that tracks the location of data stored into it.  

Next we move into the main loop of the program, since the program saw _start: in the last section, the instruction pointer continues down into the next code block. _restart:  

Since this is a calculator, first and foremost we'll need the user to input the first number of the calculation. The program begins by asking the user to input a number.  

```
.restart:
	mov ecx, prompt
	mov edx, prompt_len
	call writeprompt
```
Here, I call a function called writeprompt, this function is written at the bottom of the program so it can be referred to without the instruction pointer running into it.  

Making a function call also makes a few changes to our stack pointer. It subtracts 4 from esp automatically and places the return address of the instruction pointer to the instruction immediately following the call.  

```
writeprompt:
	mov eax, 4 ; sys_write
	mov ebx, 1 ; stdout
	; ecx and edx already hold args
	int 0x80
	ret
```
In order to print to the console, we use the system interrupt 0x80 which triggers a software interrupt that transfers execution to the Linux kernel's system call handler. The kernel examines the registers to determine which system call to execute and what arguments to pass to it. The values added into the register are interpreted by what system interrupt we used. For system calls:  

we move the value 4 into eax to tell the kernel to use sys_write  

we move the value 1 into ebx to tell the kernel to use stdout and print it to the console  

ecx must contain the data to write, and edx must contain how many bytes to write.  

Jumping back to the .restart, we've already stored the address prompt into ecx for what bytes to write, and moved the number of bytes to write into edx. These values remain in the register as call jumps the pointer to the function. So when the system interrupt hits, it has all the information it needs to print out the string "Choose a number:"  

we then use 'ret' to return, when ret is called it moves our instruction pointer back to the saved return address that was added when we first called the function. The return address is removed from the stack and esp adds 4 to replace the 4 that was subtracted when we called the function. 

Now that the instruction pointer has returned to where we called the function, the next instruction is processed.  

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
The general purpose register esi may have garbage data in it from prior use, so we clean it out by using xor to set it to 0.  

xor is a bitwise exclusive OR, it checks the bits of each passed value, since every bit of the two passed arguments are the same, it returns 0. If we xor'd two different pieces of data it would return 1. This is a common way to zero out a register.

We then copy the memory address help by esp into ecx with "mov ecx, esp".  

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
The parsenum function is a basic loop that moves through each byte of the string. Since we moved the stack pointer location into ecx in the previous instruction. Lets use the example input of 73 for this.  

In the instruction, "movzx edx, byte [ecx]", by specifying byte and using brackets around ecx, it checks the first byte in the memory address stored in ecx, 7, and moves it into edx.  

It's important to note here that when the user inputted the first number, the data is not stored as an integer but rather a string, and when they hit enter on their keyboard to submit the number to the console, a newline value was added to the data. We'll use this new line to signal the end of our data.  

We check for this new line with this section:  
```
	cmp dl, '0'
	jb .done
	cmp dl, '9'
	ja .done
```

this compares the current bit to either 0 or 9, so any nonnumerical character, such as a newline will trigger either jb or ja (jump below or jump above), however as our current bit is 7, neither condition is fulfilled and the instruction pointer moves to the next instruction.

This also means this calculator is unable to parse negative numbers, but for the scope of this project I chose to accept this restriction.  

The first step in converting the string into an integer is using what I call the subtract 0 trick:  

As a string, the byte "7" is read by the assembler as it's ascii value 55, the ascii value of 0 is 48. So we can subtract by the string "0" to get the number we want. (55-48=7)  

We do this with "sub dl, '0'"  

We use "imul esi, esi 10" to store the value into esi. imul uses the first esi to tell us where to store the resulting number, the second esi tells us to multiply the current value of esi (which was xor'd to 0) by 10, so on the first pass esi still contains 0, but this will be more relevant on the second pass.  

We then add the current byte of edx to esi, which is 0+7=7. esi now contains just the byte 7  

We then use "inc ecx" to move the pointer to the next byte of the string.  

We call parsenum again to recursivelly trigger the function again, and since we incremented 1 to ecx, edx now stores the byte of ecx+1, or the next value in our string. In this case 3.  

We then make our comparisons again and since we've not reached the end of the string, the pointer makes it to "imul esi, esi, 10" again.  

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
