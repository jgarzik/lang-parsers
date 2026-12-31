! numerical_ode.f90 - Demonstrates RECURSIVE FUNCTION with RESULT, internal
! CONTAINS subprograms, INTERFACE OPERATOR, SELECT CASE, and I/O specifiers.

MODULE vec2_mod
    IMPLICIT NONE

    TYPE :: Vec2
        REAL :: x
        REAL :: y
    END TYPE Vec2

    INTERFACE OPERATOR(+)
        MODULE PROCEDURE vec_add
    END INTERFACE OPERATOR(+)

CONTAINS

    FUNCTION vec_add(a, b) RESULT(c)
        TYPE(Vec2), INTENT(IN) :: a, b
        TYPE(Vec2) :: c
        c%x = a%x + b%x
        c%y = a%y + b%y
    END FUNCTION vec_add

END MODULE vec2_mod

PROGRAM numerical_ode
    USE vec2_mod
    IMPLICIT NONE
    INTEGER :: n, f, ios
    TYPE(Vec2) :: p, q, r

    READ(*, *, IOSTAT=ios, END=99) n
    IF (ios == 0) THEN
        SELECT CASE (n)
        CASE (:0)
            f = 1
        CASE (1:12)
            f = factorial(n)
        CASE DEFAULT
            f = -1
        END SELECT
        WRITE(*, '(A, I8)') 'fact = ', f
    END IF

    p%x = 1.0; p%y = 2.0
    q%x = 3.0; q%y = 4.0
    r = p + q
99  CONTINUE

CONTAINS

    RECURSIVE FUNCTION factorial(k) RESULT(ans)
        INTEGER, INTENT(IN) :: k
        INTEGER :: ans
        IF (k <= 1) THEN
            ans = 1
        ELSE
            ans = k * factorial(k - 1)
        END IF
    END FUNCTION factorial

END PROGRAM numerical_ode
