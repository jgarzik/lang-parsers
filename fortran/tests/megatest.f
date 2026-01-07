C Fortran 77 Fixed-Form Megatest
C Tests all F77 parser features (columns 1-5 labels, 6 continuation, 7-72 code)
C
C ============================================================
C MAIN PROGRAM
C ============================================================
      PROGRAM FIXTEST
C
C === IMPLICIT statement ===
      IMPLICIT NONE
C
C === Type declarations ===
      INTEGER I, J, K, N, IERR
      REAL X, Y, Z
      DOUBLE PRECISION DP, DP2
      LOGICAL FLAG, FLAG2
      CHARACTER*20 STR, STR2
      COMPLEX C, C2
C
C === Arrays with explicit dimensions ===
      INTEGER ARR(10)
      REAL MATRIX(5,5), GRID(3,3)
      DOUBLE PRECISION DARR(3)
C
C === PARAMETER constants ===
      PARAMETER (N = 100)
C
C === DATA statement initialization ===
      DATA X/3.14/, Y/2.718/
      DATA ARR/10*0/
      DATA DARR/1.0D0, 2.0D0, 3.0D0/
C
C === COMMON block ===
      COMMON /BLK1/ I, J
      COMMON /BLK2/ X, Y, Z
C
C === SAVE statement ===
      SAVE /BLK1/
C
C === EQUIVALENCE ===
      INTEGER EQA, EQB
      EQUIVALENCE (EQA, EQB)
C
C === EXTERNAL and INTRINSIC declarations ===
      REAL SQUARE
      EXTERNAL SQUARE
      INTRINSIC ABS, SIN, COS
C
C === DIMENSION statement (use undimensioned var) ===
      INTEGER DIMTEST
      DIMENSION DIMTEST(10)
C
C === Variable assignments ===
      I = 42
      J = -10
      K = I + J
      X = 3.14
      Y = 2.0E-5
      Z = X * Y
      DP = 1.0D0
      DP2 = 2.0D-10
      FLAG = .TRUE.
      STR = 'HELLO WORLD'
C
C === Complex number operations ===
      C = (1.0, 2.0)
      C2 = (3.0, -4.0)
      C = C + C2
C
C === Arithmetic expressions ===
      I = 1 + 2 * 3
      I = (1 + 2) * 3
      X = 2.0 ** 3
      X = -X
C
C === Relational operators (F77 dot form) ===
      FLAG = I .EQ. J
      FLAG = I .NE. J
      FLAG = I .LT. J
      FLAG = I .LE. J
      FLAG = I .GT. J
      FLAG = I .GE. J
C
C === Logical operators ===
      FLAG = .NOT. FLAG
      FLAG = FLAG .AND. .TRUE.
      FLAG = FLAG .OR. .FALSE.
      FLAG = FLAG .EQV. .TRUE.
      FLAG = FLAG .NEQV. .FALSE.
C
C === String concatenation ===
      STR = 'HELLO' // ' ' // 'WORLD'
C
C === Character substring ===
      STR2 = STR(1:5)
      STR2 = STR(7:11)
      STR2 = STR(:5)
      STR2 = STR(7:)
C
C === Array indexing ===
      ARR(1) = 10
      ARR(5) = ARR(1) + ARR(2)
      MATRIX(1,1) = 1.0
      MATRIX(2,3) = MATRIX(1,1) + 2.0
C
C === Logical IF (one-liner) ===
      IF (I .GT. 0) J = 1
      IF (FLAG) K = 2
C
C === Block IF-THEN-ELSE-ENDIF ===
      IF (I .GT. 10) THEN
        J = 100
      ENDIF
C
      IF (I .GT. 0) THEN
        J = 1
      ELSE
        J = -1
      ENDIF
C
      IF (I .GT. 10) THEN
        J = 3
      ELSEIF (I .GT. 5) THEN
        J = 2
      ELSE
        J = 0
      ENDIF
C
C === Arithmetic IF (3-way branch) ===
      X = 0.0
      IF (X) 1000, 1010, 1020
 1000 CONTINUE
      GOTO 1030
 1010 CONTINUE
      GOTO 1030
 1020 CONTINUE
 1030 CONTINUE
C
C === Labeled DO loop (F77 style) ===
      DO 100 I = 1, 10
        ARR(I) = I * I
  100 CONTINUE
C
C === Labeled DO with step ===
      DO 110, I = 1, 100, 2
        J = J + I
  110 CONTINUE
C
C === Nested labeled DO loops ===
      DO 130 I = 1, 5
        DO 120 J = 1, 5
          IF (I .EQ. J) THEN
            MATRIX(I,J) = 1.0
          ELSE
            MATRIX(I,J) = 0.0
          ENDIF
  120   CONTINUE
  130 CONTINUE
C
C === DO loop with simulated CYCLE (GOTO to CONTINUE) ===
      DO 150 I = 1, 100
        IF (I .EQ. 50) GOTO 140
        IF (I .EQ. 75) GOTO 160
        J = J + 1
  140   CONTINUE
  150 CONTINUE
  160 CONTINUE
C
C === Simulated DO WHILE using IF-GOTO ===
      I = 0
  200 IF (I .GE. 10) GOTO 210
        I = I + 1
        GOTO 200
  210 CONTINUE
C
C === PRINT statement ===
      PRINT *, 'HELLO FROM FORTRAN 77'
      PRINT *, I, J, K
C
C === FORMAT and WRITE statements ===
      WRITE(6,300) X, Y, Z
  300 FORMAT(1X,'X=',F10.3,' Y=',E12.4,' Z=',G15.6)
C
      WRITE(6,310) I, J
  310 FORMAT(1X,'I=',I5,' J=',I5)
C
      WRITE(6,320) STR
  320 FORMAT(1X,'STR=',A20)
C
C === READ statement (commented - would need input) ===
C     READ(5,330) X
C 330 FORMAT(F10.3)
C     READ *, I, J
C
C === Implied DO in output ===
      WRITE(6,340) (ARR(I), I=1,5)
  340 FORMAT(1X,'ARR=',5I5)
C
      WRITE(6,350) ((MATRIX(I,J), J=1,3), I=1,3)
  350 FORMAT(1X,3F8.2)
C
C === CALL statement ===
      CALL DUMMY
      CALL SUBWARG(X, Y)
C
C === CONTINUE statement ===
      CONTINUE
C
C === Unconditional GOTO ===
      GOTO 400
  400 CONTINUE
C
C === Computed GOTO ===
      I = 2
      GOTO (410, 420, 430), I
  410 CONTINUE
      GOTO 440
  420 CONTINUE
      GOTO 440
  430 CONTINUE
  440 CONTINUE
C
C === ASSIGN and Assigned GOTO ===
      ASSIGN 500 TO I
      GOTO I
  500 CONTINUE
C
      ASSIGN 510 TO I
      GOTO I, (500, 510, 520)
  510 CONTINUE
  520 CONTINUE
C
C === PAUSE statement ===
C     PAUSE
C     PAUSE 'CHECKPOINT'
C
C === STOP statement ===
C     STOP
C     STOP 99
C
C === Function call (external) ===
      X = SQUARE(3.0)
C
C === Intrinsic function calls ===
      X = ABS(-5.0)
      X = SIN(3.14159)
      X = COS(0.0)
C
C === End of main program ===
      END
C
C ============================================================
C SUBROUTINE - no arguments
C ============================================================
      SUBROUTINE DUMMY
      RETURN
      END
C
C ============================================================
C SUBROUTINE - with arguments
C ============================================================
      SUBROUTINE SUBWARG(A, B)
      REAL A, B
      A = A + B
      RETURN
      END
C
C ============================================================
C SUBROUTINE - with alternate returns
C ============================================================
      SUBROUTINE ALTSUB(X, *, *)
      REAL X
      IF (X .LT. 0.0) RETURN 1
      IF (X .GT. 0.0) RETURN 2
      RETURN
      END
C
C ============================================================
C SUBROUTINE - calling alternate returns
C ============================================================
      SUBROUTINE TESTALT
      REAL VAL
      VAL = 1.0
      CALL ALTSUB(VAL, *600, *610)
      RETURN
  600 CONTINUE
      RETURN
  610 CONTINUE
      RETURN
      END
C
C ============================================================
C FUNCTION - returns value
C ============================================================
      FUNCTION SQUARE(X)
      REAL SQUARE, X
      SQUARE = X * X
      RETURN
      END
C
C ============================================================
C FUNCTION - with type prefix
C ============================================================
      REAL FUNCTION CUBE(X)
      REAL X
      CUBE = X * X * X
      RETURN
      END
C
C ============================================================
C FUNCTION - integer type
C ============================================================
      INTEGER FUNCTION FACTORIAL(N)
      INTEGER N, I, RESULT
      RESULT = 1
      DO 700 I = 1, N
        RESULT = RESULT * I
  700 CONTINUE
      FACTORIAL = RESULT
      RETURN
      END
C
C ============================================================
C FUNCTION - with ENTRY statement
C ============================================================
      FUNCTION CALC(X, Y)
      REAL CALC, X, Y, ADD, SUB
      CALC = X + Y
      RETURN
      ENTRY ADD(X, Y)
      ADD = X + Y
      RETURN
      ENTRY SUB(X, Y)
      SUB = X - Y
      RETURN
      END
C
C ============================================================
C BLOCK DATA - initializes common blocks
C ============================================================
      BLOCK DATA INITBLK
      COMMON /SHARED/ A, B, C
      REAL A, B, C
      DATA A, B, C /1.0, 2.0, 3.0/
      END
