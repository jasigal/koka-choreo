import choreo

fun string/read(x : string) : exn string
  x

fun int/read(x : string) : exn int
  match parse-int(x) {
    Nothing -> throw("Could not parse as int: " ++ x)
    Just(i) -> i
  }

fun bool/read(x : string) : exn bool
  match x {
    "True" -> True
    "False" -> False
    _ -> throw("Could not parse as bool: " ++ x)
  }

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
fun bookseller() : <choreo<e>,div|e> maybe<located<int,buyer>>
  val title'   : located<string,seller> = (buyer, title) ~> seller
  val price    : located<int,seller>    = locally(seller, fn(un) {price-of(un(title'))})
  val price'   : located<int,buyer>     = (seller, price) ~> buyer
  val decision : located<bool,buyer>    = locally(buyer, fn(un) {un(price') <= budget})

  // Koka's magic with-statement,
  // see https://koka-lang.github.io/koka/doc/book.html#sec-with
  with decided <- cond(buyer, wrap(True))
  if decided then
    val date  : located<int,seller> = locally(seller, fn(un) {delivery-date(un(title'))})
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