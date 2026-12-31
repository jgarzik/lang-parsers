PROGRAM contains_test
    INTEGER :: x
    IF (x > 0) THEN
        WRITE(*, *) x
    END IF
CONTAINS
    INTEGER FUNCTION inc(n)
        INTEGER, INTENT(IN) :: n
        inc = n + 1
    END FUNCTION inc
END PROGRAM contains_test
