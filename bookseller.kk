import choreo
import std/async/async

fun string/dec(x : string) : exn string
  x

fun string/enc(x : string) : string
  x

fun int/dec(x : string) : exn int
  match parse-int(x) {
    Nothing -> throw("Could not parse as int: " ++ x)
    Just(i) -> i
  }

fun int/enc(x : int) : string
  show(x)

fun bool/dec(x : string) : exn bool
  match x {
    "True" -> True
    "False" -> False
    _ -> throw("Could not parse as bool: " ++ x)
  }

fun bool/enc(x : bool) : string
  show(x)

// Bookseller example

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
fun bookseller(name : string) : <choreo<<console|e>>,div,console|e> maybe<located<int,buyer>>
  val tag = "\x1b[1;31mbookseller(" ++ name ++ ")>\x1b[0m "
  println(tag ++ "(buyer, title) ~> seller")
  val title'   : located<string,seller> = (buyer, title) ~> seller
  println(tag ++ "seller getting price")
  val price    : located<int,seller>    = locally(seller) fn(un) {
    println(tag ++ "seller calculating price")
    price-of(un(title'))
  }
  println(tag ++ "(seller, price) ~> buyer")
  val price'   : located<int,buyer>     = (seller, price) ~> buyer
  println(tag ++ "buyer making decision")
  val decision : located<bool,buyer>    = locally(buyer) fn(un) {
    println(tag ++ "buyer calculating decision")
    un(price') <= budget
  }

  // Koka's magic with-statement,
  // see https://koka-lang.github.io/koka/doc/book.html#sec-with
  println(tag ++ "branching")
  with decided <- cond(buyer, decision)
  println(tag ++ "decision is: " ++ show(decided))
  if decided then
    println(tag ++ "seller getting date")
    val date  : located<int,seller> = locally(seller) fn(un) {
      println(tag ++ "buyer calculating date")
      delivery-date(un(title'))
    }
    println(tag ++ "(seller, date) ~> buyer")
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
    bookseller("")
  // Koka knows how to `show` our type from above so this works
  println(res)

fun main-async()
  val net = new-local-network(["buyer", "seller"])
  val buyer-comp = fn() {run-network-local(net, "buyer", fn() {epp("buyer", fn() {bookseller("B")})})}
  val seller-comp = fn() {run-network-local(net, "seller", fn() {epp("seller", fn() {bookseller("S")})})}
  println("Started running")
  val res = list/interleavedx([buyer-comp, seller-comp])
  println("Results are:")
  println(res.map(exn/maybe))