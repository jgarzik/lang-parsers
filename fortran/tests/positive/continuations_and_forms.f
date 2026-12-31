C     Fixed-form continuation, blank COMMON //, FORMAT doubled quotes, GO TO
      PROGRAM FIXTST
      INTEGER I, J, K
      COMMON // I, J
      I = 1; J = 2
      K = I +
     &    J +
     1    3
      GO TO (10, 20), I
   10 CONTINUE
   20 WRITE(6, 100) K
  100 FORMAT(1X, 'It''s ) ok: ', I5)
      END
