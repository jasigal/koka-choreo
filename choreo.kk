import map

// Framework

// We don't have type level strings, so cheat a bit.
// V is the kind of value types
type proxy<l::V>
  Proxy(name : string)

type located<a::V,l::V>
  Wrap(unwrap : a)
  Empty

// Automatically generated.
// Shows a string representation of the `located` type.
pub fun located/show(this : located<a,b>, ?show : (a) -> e string) : e string
  match this
    Wrap(unwrap) -> "Wrap(unwrap: " ++ unwrap.?show ++ ")"
    Empty -> "Empty"

// Our choreography effect.
// Note that since `choreo` contains itself (`comp` in `cond`), it must be
// as a `div` effect and so the types of these operations are `<choreo<e>,div>`
// as opposed to `<choreo<e>>`.
div effect choreo<e::E>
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

// Single-threaded handler from section 5.3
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

// Network effect

effect network<e::E>
  ctl run(comp : () -> <div|e> a) : a
  ctl send(msg : a, loc : string) : ()
  ctl recv(loc : string) : a
  ctl broadcast(msg : a) : ()

// Given a location `loc`, do the endpoint projection
fun epp(loc' : string, choreo : () -> <choreo<<exn|e>>,div,exn|e> a) : <network<<exn|e>>,div,exn|e> a
  with handler
    ctl locally(loc, comp)
      if loc.name == loc' then
        val res = run(fn() {
          wrap(comp(unwrap))
        })
        resume(res)
      else
        resume(Empty)
    ctl comm(from, msg, to)
      if from.name == loc' then
        send(unwrap(msg), to.name)
        resume(Empty)
      else if to.name == loc' then
        val res = wrap(recv(from.name))
        resume(res)
      else
        resume(Empty)
    ctl cond(loc, value, comp)
      if loc.name == loc' then
        val res =
          broadcast(unwrap(value))
          with epp(loc')
          comp(unwrap(value))
        resume(res)
      else
        val res =
          val msg = recv(loc.name)
          with epp(loc')
          comp(msg)
        resume(res)
  with mask<network>
  choreo()

// Existential type using Rank-2 types
// Types which can be turned into a string
type dyn
  Dyn(get : forall<r,e> (forall<a> (a, a -> e string) -> e r) -> e r)

val test = Dyn(fn(f) {f(1, show)})

fun print-dyn(x : dyn) : <console> ()
  (x.get)(fn(y, showy) {print(showy(y))})

// Example

// Our 'singleton' types for locations
type buyer
val buyer : proxy<buyer> = Proxy("buyer")

type seller
val seller : proxy<seller> = Proxy("seller")

// Helper functions to have the example read better
val title : located<string,buyer> = wrap("Warbreaker")
fun price-of(book : string) : int
  30 // A fair price
val budget = 40
fun delivery-date(book : string) : int
  91 // April 1st on a non-leap year ;)

// The classic bookseller example
fun bookseller() : <choreo<e>,div|e> maybe<located<int,buyer>>
  val title'   : located<string,seller> = (buyer, title) ~> seller
  val price    : located<int,seller>    = seller % (fn(un) {price-of(un(title'))})
  val price'   : located<int,buyer>     = (seller, price) ~> buyer
  val decision : located<bool,buyer>    = buyer % (fn(un) {un(price') <= budget})

  // Koka's magic with-statement,
  // see https://koka-lang.github.io/koka/doc/book.html#sec-with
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
  // Koka knows how to `show` our type from above so this works
  println(res)