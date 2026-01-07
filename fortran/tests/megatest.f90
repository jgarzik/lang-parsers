! Fortran 90 Megatest - Comprehensive Syntax Coverage
! Tests all parser features for free-form source

program megatest
  implicit none

  ! === Type declarations ===
  integer :: i, j, k
  integer :: m
  real :: x, y, z
  real(8) :: d1, d2
  double precision :: dp
  complex :: c1, c2
  logical :: flag
  character(20) :: str
  character(len=50) :: longstr

  ! === Array declarations ===
  integer :: arr(10)
  real :: matrix(5, 5)
  integer :: vec(100) = 0
  logical :: mask(5, 5)
  real :: result_arr(5, 5)

  ! === Allocatable and pointer declarations ===
  integer, allocatable :: dyn_arr(:)
  real, allocatable :: dyn_matrix(:,:)
  integer, pointer :: ptr
  integer, target :: ptr_target

  ! === Attributes ===
  integer, parameter :: n = 100
  real, parameter :: pi = 3.14159
  integer, dimension(10) :: darr

  ! === SAVE, EXTERNAL, INTRINSIC statements ===
  save dp
  external dummy_external
  intrinsic sin, cos

  ! === DATA statement ===
  data arr /1, 2, 3, 4, 5, 6, 7, 8, 9, 10/

  ! === COMMON block ===
  common /blk1/ x, y, z
  common /blk2/ i, j
  common k, m

  ! === EQUIVALENCE statement ===
  equivalence (x, d1)

  ! === NAMELIST statement ===
  namelist /input_list/ i, j, k
  namelist /output_list/ x, y, z

  ! === Complex literals ===
  c1 = (1.0, 2.0)
  c2 = (0.0, 1.0)
  c1 = (3.14, -2.71)

  ! === Variable initialization ===
  i = 42
  j = -10
  k = i + j
  x = 3.14
  y = 2.0e-5
  z = x * y
  d1 = 1.0d10
  flag = .true.
  str = 'Hello World'

  ! === Expressions ===
  i = 1 + 2 * 3
  i = (1 + 2) * 3
  x = 2.0 ** 3 ** 2
  x = -x
  x = +y

  ! === Relational operators ===
  flag = i .eq. j
  flag = i .ne. j
  flag = i .lt. j
  flag = i .le. j
  flag = i .gt. j
  flag = i .ge. j
  flag = i == j
  flag = i /= j
  flag = i < j
  flag = i <= j
  flag = i > j
  flag = i >= j

  ! === Logical operators ===
  flag = .not. flag
  flag = flag .and. .true.
  flag = flag .or. .false.
  flag = flag .eqv. .true.
  flag = flag .neqv. .false.

  ! === String concatenation ===
  str = 'Hello' // ' ' // 'World'

  ! === Array indexing ===
  arr(1) = 10
  arr(5) = arr(1) + arr(2)
  matrix(1, 1) = 1.0

  ! === Inline IF statement ===
  if (i > 0) j = 1
  if (flag) k = 2

  ! === IF construct ===
  if (i > 10) then
    j = 100
  end if

  if (i > 0) then
    j = 1
  else
    j = -1
  end if

  if (i > 10) then
    j = 3
  else if (i > 5) then
    j = 2
  else if (i > 0) then
    j = 1
  else
    j = 0
  end if

  ! === DO construct ===
  do i = 1, 10
    arr(i) = i * i
  end do

  do i = 1, 100, 2
    j = j + i
  end do

  do
    i = i + 1
    if (i > 100) exit
  end do

  do while (i < 200)
    i = i + 1
  end do

  ! === Nested constructs ===
  do i = 1, 5
    do j = 1, 5
      if (i == j) then
        matrix(i, j) = 1.0
      else
        matrix(i, j) = 0.0
      end if
    end do
  end do

  ! === CYCLE and EXIT ===
  do i = 1, 100
    if (i == 50) cycle
    if (i == 75) exit
    j = j + 1
  end do

  ! === SELECT CASE construct ===
  select case (i)
    case (1)
      j = 10
    case (2, 3, 4)
      j = 20
    case (5:10)
      j = 30
    case (11:)
      j = 40
    case (:0)
      j = 50
    case default
      j = 0
  end select

  ! Character SELECT CASE
  select case (str)
    case ('hello')
      i = 1
    case ('world')
      i = 2
    case default
      i = 0
  end select

  ! === WHERE construct ===
  where (mask)
    result_arr = 1.0
  end where

  where (mask)
    result_arr = 1.0
  elsewhere
    result_arr = 0.0
  end where

  ! Single-line WHERE
  where (matrix > 0.0) result_arr = matrix

  ! === FORALL construct ===
  forall (i = 1:5)
    arr(i) = i * 2
  end forall

  forall (i = 1:5, j = 1:5)
    matrix(i, j) = i + j
  end forall

  ! FORALL with mask
  forall (i = 1:5, arr(i) > 0)
    arr(i) = arr(i) + 1
  end forall

  ! Single-line FORALL
  forall (i = 1:10) arr(i) = 0

  ! === ALLOCATE/DEALLOCATE/NULLIFY ===
  allocate(dyn_arr(100))
  allocate(dyn_matrix(10, 10))
  allocate(dyn_arr(50), stat=i)

  deallocate(dyn_arr)
  deallocate(dyn_matrix, stat=j)

  nullify(ptr)

  ! === Pointer assignment ===
  ptr => ptr_target

  ! === GOTO statements ===
  goto 100
100 continue
  go to 200
200 continue

  ! === PRINT statements ===
  print *, 'Hello'
  print *, i, j, k
  print *, 'Result:', i

  ! === CALL statements ===
  call dummy_sub
  call dummy_sub()
  call sub_with_args(i, j, k)

  ! === CONTINUE and STOP ===
  continue

  ! === Array constructor ===
  arr = (/ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 /)

  ! === Array constructor with implied-do ===
  arr = (/ (i*2, i=1,5) /)
  arr = (/ (i, i=1,10) /)
  arr = (/ (i*i, i=1,10,2) /)
  arr = (/ 1, (i, i=2,9), 10 /)

  ! === READ/WRITE statements ===
  read *, i
  read *, i, j, k
  write(*, *) 'Hello'
  write(*, '(A)') 'Formatted'
  write(unit=6, fmt=*) i, j
  read(5, *) x, y

  ! === OPEN/CLOSE statements ===
  open(unit=10, file='test.txt', status='new')
  close(10)
  open(10, file='data.dat', access='sequential')
  close(unit=10, status='delete')

  ! === INQUIRE statement ===
  inquire(unit=10, opened=flag)
  inquire(file='test.txt', exist=flag)

  ! === File positioning ===
  rewind 10
  rewind(10)
  backspace 10
  backspace(10)
  endfile 10
  endfile(10)

end program megatest

! === SUBROUTINE definitions ===
subroutine simple_sub
  implicit none
  print *, 'In simple_sub'
end subroutine simple_sub

subroutine sub_with_args(a, b, c)
  implicit none
  integer, intent(in) :: a, b
  integer, intent(out) :: c
  c = a + b
end subroutine sub_with_args

subroutine sub_no_parens
  implicit none
end subroutine

! === FUNCTION definitions ===
function add_ints(x, y)
  implicit none
  integer, intent(in) :: x, y
  integer :: add_ints
  add_ints = x + y
end function add_ints

integer function typed_func(n)
  implicit none
  integer, intent(in) :: n
  typed_func = n * 2
end function typed_func

function with_result(x) result(res)
  implicit none
  integer, intent(in) :: x
  integer :: res
  res = x + 1
end function with_result

! === MODULE definition ===
module mymodule
  implicit none
  integer :: module_var = 42
  real, parameter :: module_const = 3.14
end module mymodule

! === Subroutine using USE statement ===
subroutine use_test_sub
  use mymodule
  implicit none
  integer :: local_var
  local_var = module_var
  print *, local_var
end subroutine use_test_sub

! === Derived type definitions ===
module types_module
  implicit none

  ! Simple derived type
  type :: point
    real :: x
    real :: y
  end type point

  ! Derived type with array component
  type :: vector3d
    real :: coords(3)
  end type vector3d

  ! Nested derived type
  type :: line
    type(point) :: start
    type(point) :: finish
  end type line

  ! Type with multiple components
  type :: person
    character(len=50) :: name
    integer :: age
    real :: height
  end type person

contains

  subroutine use_types
    implicit none
    type(point) :: p1, p2
    type(line) :: myline
    type(person) :: someone
    real :: distance

    ! Member access with %
    p1%x = 1.0
    p1%y = 2.0
    p2%x = 4.0
    p2%y = 6.0

    ! Nested member access
    myline%start%x = 0.0
    myline%start%y = 0.0
    myline%finish%x = 10.0
    myline%finish%y = 10.0

    ! Character and integer members
    someone%name = 'John'
    someone%age = 30
    someone%height = 1.75

    ! Expression with member access
    distance = sqrt((p2%x - p1%x)**2 + (p2%y - p1%y)**2)
  end subroutine use_types

end module types_module

! === BLOCK DATA program unit ===
block data init_common
  implicit none
  integer :: shared_i, shared_j
  real :: shared_x, shared_y
  common /shared_block/ shared_i, shared_j, shared_x, shared_y
  data shared_i, shared_j /1, 2/
  data shared_x, shared_y /1.0, 2.0/
end block data init_common

block data
  implicit none
  integer :: anon_var
  common /anon_block/ anon_var
  data anon_var /42/
end block data

! === Subroutine with ENTRY statements ===
subroutine multi_entry(a, b, result)
  implicit none
  real, intent(in) :: a, b
  real, intent(out) :: result

  result = a + b
  return

entry subtract_entry(a, b, result)
  result = a - b
  return

entry multiply_entry(a, b, result)
  result = a * b
  return

end subroutine multi_entry

! === Function with ENTRY ===
function compute(x) result(res)
  implicit none
  real, intent(in) :: x
  real :: res

  res = x * 2.0
  return

entry compute_squared(x) result(res)
  res = x * x
  return

end function compute

! === Module with PUBLIC/PRIVATE access control ===
module access_control_module
  implicit none
  private
  public :: public_var, public_sub

  integer :: public_var = 10
  integer :: private_var = 20
  real :: another_private = 3.14

contains

  subroutine public_sub
    print *, public_var
  end subroutine public_sub

  subroutine private_sub
    print *, private_var
  end subroutine private_sub

end module access_control_module

! === Module with interface block ===
module interface_module
  implicit none

  interface
    subroutine external_sub(x)
      real, intent(in) :: x
    end subroutine external_sub

    function external_func(n) result(r)
      integer, intent(in) :: n
      integer :: r
    end function external_func
  end interface

  interface generic_name
    module procedure int_version
    module procedure real_version
  end interface generic_name

contains

  subroutine int_version(i)
    integer, intent(in) :: i
    print *, i
  end subroutine int_version

  subroutine real_version(r)
    real, intent(in) :: r
    print *, r
  end subroutine real_version

end module interface_module

! === Test new features: named constructs, operator interfaces, function prefixes ===

! Test named constructs in a subroutine (to avoid multiple main programs)
subroutine test_named_constructs
  implicit none
  integer :: i, j, x, code

  ! Named DO construct
  outer: do i = 1, 10
    if (i > 5) exit outer
  end do outer

  ! Named IF construct
  x = 5
  check: if (x > 0) then
    x = x + 1
  else
    x = 0
  end if check

  ! Named SELECT CASE construct
  code = 1
  dispatch: select case (code)
    case (1)
      print *, 'one'
    case default
      print *, 'other'
  end select dispatch

end subroutine test_named_constructs

! RECURSIVE function
recursive function factorial(n) result(res)
  implicit none
  integer, intent(in) :: n
  integer :: res
  if (n <= 1) then
    res = 1
  else
    res = n * factorial(n - 1)
  end if
end function factorial

! PURE function
pure function add_pure(a, b)
  implicit none
  integer, intent(in) :: a, b
  integer :: add_pure
  add_pure = a + b
end function add_pure

! ELEMENTAL function
elemental function square_elem(x)
  implicit none
  real, intent(in) :: x
  real :: square_elem
  square_elem = x * x
end function square_elem

! RECURSIVE with type prefix
recursive integer function fib(n) result(res)
  implicit none
  integer, intent(in) :: n
  if (n <= 2) then
    res = 1
  else
    res = fib(n-1) + fib(n-2)
  end if
end function fib

! PURE with type prefix
pure real function multiply_pure(a, b)
  implicit none
  real, intent(in) :: a, b
  multiply_pure = a * b
end function multiply_pure

! Operator interface module
module operator_interface_test
  implicit none

  type :: vector2d
    real :: x, y
  end type vector2d

  interface operator (+)
    module procedure add_vectors
  end interface

  interface assignment (=)
    module procedure assign_from_real
  end interface

contains

  function add_vectors(v1, v2) result(res)
    type(vector2d), intent(in) :: v1, v2
    type(vector2d) :: res
    res%x = v1%x + v2%x
    res%y = v1%y + v2%y
  end function add_vectors

  subroutine assign_from_real(v, r)
    type(vector2d), intent(out) :: v
    real, intent(in) :: r
    v%x = r
    v%y = r
  end subroutine assign_from_real

end module operator_interface_test

! === Test new F90 features: subroutine prefixes, DIMENSION, IMPLICIT ===

! RECURSIVE SUBROUTINE
recursive subroutine recursive_sub(n)
  implicit none
  integer, intent(inout) :: n
  if (n > 0) then
    n = n - 1
    call recursive_sub(n)
  end if
end subroutine recursive_sub

! PURE SUBROUTINE
pure subroutine pure_sub(a, b, result)
  implicit none
  integer, intent(in) :: a, b
  integer, intent(out) :: result
  result = a + b
end subroutine pure_sub

! ELEMENTAL SUBROUTINE
elemental subroutine elemental_sub(x, y)
  implicit none
  real, intent(in) :: x
  real, intent(out) :: y
  y = x * 2.0
end subroutine elemental_sub

! Test standalone DIMENSION statement
subroutine test_dimension_stmt
  implicit none
  integer :: arr1
  real :: matrix
  integer :: arr2
  dimension arr1(10)
  dimension matrix(5, 5)
  dimension :: arr2(20)
  arr1(1) = 1
  matrix(1, 1) = 1.0
  arr2(1) = 2
end subroutine test_dimension_stmt

! Test full IMPLICIT statement
subroutine test_implicit_stmt
  implicit integer (i-n)
  implicit real (a-h, o-z)
  i = 1
  j = 2
  a = 1.0
  x = 2.0
end subroutine test_implicit_stmt

! Test assumed-size arrays
subroutine test_assumed_size(arr, n)
  implicit none
  integer, intent(in) :: n
  integer, intent(in) :: arr(*)
  integer :: i
  do i = 1, n
    print *, arr(i)
  end do
end subroutine test_assumed_size

! Test assumed-size with explicit lower bound
subroutine test_assumed_size_2d(matrix, rows)
  implicit none
  integer, intent(in) :: rows
  real, intent(in) :: matrix(rows, *)
  print *, matrix(1, 1)
end subroutine test_assumed_size_2d

! Test SEQUENCE in TYPE definition
module test_sequence_module
  implicit none
  type :: seq_point
    sequence
    real :: x, y
  end type seq_point
end module test_sequence_module

