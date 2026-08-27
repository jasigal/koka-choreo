// Framework

type proxy<l::V>
  Proxy

type located<a::V,l::V>
  Wrap(unwrap : a)
  Empty

// Automatically generated.
// Shows a string representation of the `located` type.
pub fun located/show(this : located<a,b>, ?show : (a) -> e string) : e string
  match this
    Wrap(unwrap) -> "Wrap(unwrap: " ++ unwrap.?show ++ ")"
    Empty -> "Empty"

div effect choreo<e>
  ctl locally(loc : proxy<l>, comp : (forall<b> located<b,l> -> <div|e> b) -> <div|e> a) : located<a,l>
  ctl comm(from : proxy<l1>, msg : located<a,l1>, to : proxy<l2>) : located<a,l2>
  ctl cond(loc : proxy<l>, value : located<a,l>, comp : a -> <choreo<e>,div|e> b) : b

fun wrap(x : a) : located<a,l>
  Wrap(x)

fun unwrap(x : located<a,l>) : exn a
  match x {
    Wrap(y) -> y
    Empty -> throw("Should never happen in a well-type choreography!")
  }

fun (~>)(from_and_msg, to)
  val (from, msg) = from_and_msg
  comm(from, msg, to)

fun (%)(loc : proxy<l>, comp : (forall<b> located<b,l> -> <div|e> b) -> <div|e> a) : <choreo<e>,div> located<a,l>
  locally(loc, comp)

fun run-choreo(choreo : () -> <choreo<<exn|e>>,div,exn|e> a) : <div,exn|e> a
  with handler
    ctl locally(loc, comp)
      val res = wrap(comp(unwrap))
      resume(res)
    ctl comm(from, msg, to)
      val res = wrap(unwrap(msg))
      resume(res)
    ctl cond(loc, value, comp)
      val res =
        with run-choreo
        comp(unwrap(value))
      resume(res)
  choreo()

// Example

type buyer
val buyer : proxy<buyer> = Proxy

type seller
val seller : proxy<seller> = Proxy

val title : located<string,buyer> = wrap("Warbreaker")
fun price-of(book : string) : int
  30
val budget = 40
fun delivery-date(book : string) : int
  91 // April 1st on a non-leap year ;)

fun bookseller() : <choreo<e>,div|e> maybe<located<int,buyer>>
  val title'   : located<string,seller> = (buyer, title) ~> seller
  val price    : located<int,seller>    = seller % (fn(un) {price-of(un(title'))})
  val price'   : located<int,buyer>     = (seller, price) ~> buyer
  val decision : located<bool,buyer>    = buyer % (fn(un) {un(price') <= budget})

  with decided <- cond(buyer, decision)
  if decided then
    val date  : located<int,seller> = seller % (fn(un) {delivery-date(un(title'))})
    val date' : located<int,buyer>  = (seller, date) ~> buyer
    Just(date')
  else
    Nothing

// Prints:
//   Just(Wrap(unwrap: 91))
// i.e. the result of `delivery-date`
fun main()
  val res =
    with run-choreo
    bookseller()
  println(res)