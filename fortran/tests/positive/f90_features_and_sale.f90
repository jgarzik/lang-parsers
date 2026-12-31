! Free-form & continuations, semicolons, Sale unreserved keywords,
! 0-arg calls, keyword args, -2**2, 1.EQ.2, 1.0D10, char/logical kinds,
! I/O & constructs inside IF/DO/SELECT, CONTAINS in PROGRAM/SUB/FUNC.

PROGRAM f90_audit_cases
    IMPLICIT NONE
    INTEGER :: i, x, arr(3), st
    INTEGER :: do, format
    REAL :: real(3), dval
    CHARACTER(LEN=16) :: s, rflag, wflag
    LOGICAL :: flag
    INTEGER, ALLOCATABLE :: dyn(:)
    INTEGER, TARGET :: tgt
    INTEGER, POINTER :: ptr

    ! Sale-style unreserved keyword assignments
    do = 1; format = 2
    real(1) = 5.0D2

    ! Free-form '&' continuations (split expression & split string)
    x = 1 + &
        2 + &
        3
    s = 'hel&
        &lo'

    ! Precedence, 1.EQ.2, prefix char kind, logical kind suffix
    dval = -2 ** 2 + 2 ** (-3) + 1.0D10
    flag = (1.EQ.2) .OR. .TRUE._4
    s = 1_'prefix_kind'

    ! 0-arg call, keyword args, array-element substring, 3-item implied-DO
    x = zero_arg()
    x = with_kw(1, k=2)
    arr = (/ (i, i + 1, i + 2, i = 1, 1) /)
    s = s(1:3)

    ! I/O, ALLOCATE, nested SELECT/WHERE, labels, and empty bodies inside IF/DO
    IF (flag) THEN
        ALLOCATE(dyn(4), STAT=st)
        READ(10, '(I5)', END=90) x
        INQUIRE(10, READ=rflag, WRITE=wflag)
        ptr => tgt
        SELECT CASE (x)
        CASE (1)
            WRITE(*, *) x
        CASE DEFAULT
            DEALLOCATE(dyn)
        END SELECT
90      CONTINUE
    END IF

    IF (.FALSE.) THEN
    END IF

    DO i = 1, 3
    END DO

CONTAINS

    INTEGER FUNCTION zero_arg()
        zero_arg = 42
    END FUNCTION zero_arg

    INTEGER RECURSIVE FUNCTION with_kw(a, k) RESULT(out)
        INTEGER, INTENT(IN) :: a, k
        out = a + k
    END FUNCTION with_kw

END PROGRAM f90_audit_cases
