C     legacy_gauss.f - Fixed-form Fortran demonstrating column-6
C     continuations, numeric labels (cols 1-5), blank COMMON, DATA,
C     labeled DO loops, and FORMAT with doubled quotes.
      PROGRAM GAUSS
      IMPLICIT DOUBLE PRECISION (A-H, O-Z)
      COMMON // A(3), B(3)
      DATA A / 1.0D0, 2.0D0, 3.0D0 /
      DATA B / 4.0D0, 5.0D0, 6.0D0 /
      SUM = 0.0D0
      DO 10 I = 1, 3
         SUM = SUM +
     +         A(I) * B(I)
   10 CONTINUE
      WRITE(6, 100) SUM
  100 FORMAT(1X, 'It''s sum = ', F10.3)
      STOP
      END
