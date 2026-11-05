
include 'emu8086.inc'

.model small
.stack 100H

.data
    NUM1 DB ?
    NUM2 DB ? 


.code
main proc

    MOV AX, @DATA
    MOV DS, AX

    PRINT 'First number input: '
    MOV AH, 01H
    INT 21H

    SUB AL, 30H
    MOV NUM1, AL

    CALL NEWLINE

    PRINT 'Second number input: '
    MOV AH, 01H
    INT 21H

    SUB AL, 30H
    MOV NUM2, AL

    CALL NEWLINE

    PRINT 'RESULT: '

    ; Multiplication
    MOV AL, NUM1
    MOV BL, NUM2
    MUL BL
    ; Convert result into decimal digits
    MOV BL, 10
    DIV BL 
    ;SAVE QUOTIENT IN AL  
    MOV DL,AL
    ADD DL, 30H
    MOV AH, 02H
    INT 21H 
    ; Save remainder IN AH
    MOV DL,AH
    ADD DL, 30H    
    MOV AH, 02H
    INT 21H


    MOV AH, 4CH
    INT 21H

main endp

NEWLINE PROC
    MOV DL, 10
    MOV AH, 02H
    INT 21H

    MOV DL, 13
    MOV AH, 02H
    INT 21H

    RET
NEWLINE ENDP

end main
