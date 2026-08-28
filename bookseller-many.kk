module bookseller-many

import choreo
import std/async/async

fun proxy/enc(x : proxy<l>) : string
  x.name

fun proxy/dec(x : string) : exn proxy<l>
  Proxy(x)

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

fun unit/dec(x : string) : exn unit
  match x {
    "()" -> ()
    _ -> throw("Could not parse as unit: " ++ x)
  }

fun unit/enc(x : unit) : string
  show(x)

// Bookseller example

// Our 'singleton' types for locations
type buyer1
val buyer1 : proxy<buyer1> = Proxy("buyer1")

type buyer2
val buyer2 : proxy<buyer2> = Proxy("buyer2")

type buyer3
val buyer3 : proxy<buyer3> = Proxy("buyer3")

type seller
val seller : proxy<seller> = Proxy("seller")

// Existential type using Rank-2 types
// Proxy over some location
type some-proxy
  Some(get : forall<r,e> (forall<l> proxy<l> -> e r) -> e r)

// Embed a location into the existential type
fun some-proxy(l : proxy<l>) : some-proxy
  Some(fn(f) {f(l)})

// Eliminator for the existential type
fun some-location(x : some-proxy, comp : forall<l> proxy<l> -> e r) : e r
  (x.get)(comp)

// Get the name of some location
fun some-name(x : some-proxy) : string
  with l <- some-location(x)
  l.name

fun some-proxy/enc(x : some-proxy) : string
  some-name(x)

fun some-proxy/dec(x : string) : exn some-proxy
  some-proxy(Proxy(x))

// Participants can dynamically join
// effect dynamic
//   ctl join(member : proxy<l1>, new : proxy<l2>) : located<proxy<l2>,l1>

// Helper functions to have the example read better
fun get-title(loc : proxy<l>) : exn located<string,l>
  match loc.name
    "buyer1" -> wrap("Warbreaker")
    "buyer2" -> wrap("Elantris")
    "buyer3" -> wrap("The Sunlit Man")
fun price-of(book : string) : exn int
  match book
    "Warbreaker" -> 20 
    "Elantris" -> 25
    "The Sunlit Man" -> 30
val budget = 40
fun delivery-date(book : string) : int
  91 // April 1st on a non-leap year ;)

alias un<l,e> = forall<a> located<a,l> -> <div,exn|e> a

fun bookseller(some-buyers : list<located<some-proxy,seller>>) : <choreo<<exn|e>>,div,exn|e> located<(),seller>
  match some-buyers {
    Nil -> wrap(())
    Cons(some-buyer, rest) ->
      locally(seller) fn(un : un<_,_>) {
        val some-buyer' =
          with mask<choreo>
          un(some-buyer)
        with buyer <- some-location(some-buyer')
        val title' = (buyer, get-title(buyer)) ~> seller
        val price = locally(seller) fn(un' : un<_,_>) {
          with mask<choreo>
          // Note that `un` also type checks here since we're at the seller
          price-of(un'(title'))
        }
        val price' = (seller, price) ~> buyer
        val decision = locally(buyer) fn(un' : un<_,_>) {
          with mask<choreo>
          un'(price') <= budget
        }

        val _ = 
          with decided <- cond(buyer, decision)
          if decided then
            val date = locally(seller) fn(un' : un<_,_>) {
              with mask<choreo>
              delivery-date(un'(title'))
            }
            val date' = (seller, date) ~> buyer
            ()
        val res = bookseller(rest)
        val res' =
          with mask<choreo>
          un(res)
        res'
      }
  }

fun main()
  val buyers = [some-proxy(buyer1), some-proxy(buyer2), some-proxy(buyer3)].map(wrap)
  val res =
    with run-choreo
    bookseller(buyers)
  // Koka knows how to `show` our type from above so this works
  println(res)