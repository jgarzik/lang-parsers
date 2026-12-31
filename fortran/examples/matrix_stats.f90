! matrix_stats.f90 - Fortran 90 module, derived types, allocatable arrays,
! array sections, WHERE/ELSEWHERE, and implied-DO constructors.

MODULE stats_mod
    IMPLICIT NONE
    PRIVATE
    PUBLIC :: Summary, compute_summary

    TYPE :: Summary
        REAL :: mean
        REAL :: min_val
        REAL :: max_val
    END TYPE Summary

CONTAINS

    FUNCTION compute_summary(xs) RESULT(res)
        REAL, INTENT(IN) :: xs(:)
        TYPE(Summary) :: res
        INTEGER :: i, n
        REAL :: total

        n = SIZE(xs)
        total = 0.0
        res%min_val = xs(1)
        res%max_val = xs(1)
        DO i = 1, n
            total = total + xs(i)
            IF (xs(i) < res%min_val) res%min_val = xs(i)
            IF (xs(i) > res%max_val) res%max_val = xs(i)
        END DO
        res%mean = total / REAL(n)
    END FUNCTION compute_summary

END MODULE stats_mod

PROGRAM matrix_stats_demo
    USE stats_mod, ONLY: Summary, compute_summary
    IMPLICIT NONE
    REAL, ALLOCATABLE :: vals(:)
    REAL :: clamped(5)
    TYPE(Summary) :: s
    INTEGER :: i, st

    ALLOCATE(vals(5), STAT=st)
    IF (st /= 0) STOP 1

    vals = (/ (REAL(i) * 1.5, i = 1, 5) /)
    WHERE (vals > 4.0)
        clamped = 4.0
    ELSEWHERE
        clamped = vals
    END WHERE

    s = compute_summary(clamped(1:5))
    WRITE(*, *) s%mean, s%min_val, s%max_val
    DEALLOCATE(vals, STAT=st)
END PROGRAM matrix_stats_demo
