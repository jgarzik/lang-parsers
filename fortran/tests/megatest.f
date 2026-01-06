C Fortran Fixed-Form Megatest
C Tests parser features for fixed-form source (columns 7-72)
      PROGRAM FIXTEST
      IMPLICIT NONE
C === Type declarations ===
      INTEGER I, J, K
      REAL X, Y, Z
      DOUBLE PRECISION DP
      LOGICAL FLAG
      CHARACTER*20 STR
C === Arrays ===
      INTEGER ARR(10)
      REAL MATRIX(5,5)
C === Parameters ===
      INTEGER N
      PARAMETER (N = 100)
C === Variable assignment ===
      I = 42
      J = -10
      K = I + J
      X = 3.14
      Y = 2.0E-5
      Z = X * Y
      FLAG = .TRUE.
      STR = 'HELLO'
C === Expressions ===
      I = 1 + 2 * 3
      I = (1 + 2) * 3
      X = 2.0 ** 3
      X = -X
C === Relational operators ===
      FLAG = I .EQ. J
      FLAG = I .NE. J
      FLAG = I .LT. J
      FLAG = I .LE. J
      FLAG = I .GT. J
      FLAG = I .GE. J
C === Logical operators ===
      FLAG = .NOT. FLAG
      FLAG = FLAG .AND. .TRUE.
      FLAG = FLAG .OR. .FALSE.
C === String concatenation ===
      STR = 'HELLO' // ' ' // 'WORLD'
C === Array indexing ===
      ARR(1) = 10
      ARR(5) = ARR(1) + ARR(2)
      MATRIX(1,1) = 1.0
C === Inline IF ===
      IF (I .GT. 0) J = 1
      IF (FLAG) K = 2
C === IF-THEN-ELSE ===
      IF (I .GT. 10) THEN
        J = 100
      END IF
      IF (I .GT. 0) THEN
        J = 1
      ELSE
        J = -1
      END IF
      IF (I .GT. 10) THEN
        J = 3
      ELSE IF (I .GT. 5) THEN
        J = 2
      ELSE
        J = 0
      END IF
C === DO loops ===
      DO I = 1, 10
        ARR(I) = I * I
      END DO
      DO I = 1, 100, 2
        J = J + I
      END DO
      DO WHILE (I .LT. 200)
        I = I + 1
      END DO
C === Nested constructs ===
      DO I = 1, 5
        DO J = 1, 5
          IF (I .EQ. J) THEN
            MATRIX(I,J) = 1.0
          ELSE
            MATRIX(I,J) = 0.0
          END IF
        END DO
      END DO
C === CYCLE and EXIT ===
      DO I = 1, 100
        IF (I .EQ. 50) CYCLE
        IF (I .EQ. 75) EXIT
        J = J + 1
      END DO
C === PRINT statements ===
      PRINT *, 'HELLO'
      PRINT *, I, J, K
C === CALL statements ===
      CALL DUMMY
C === CONTINUE ===
      CONTINUE
      END PROGRAM FIXTEST
