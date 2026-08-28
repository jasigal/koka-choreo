# Choreographic programming in Koka

We use effects and handlers to implement choreographic programming in [Koka](https://koka-lang.github.io) (v3.2.2).

The implementation is essentially a translation of "HasChor: Functional Choreographic Programming for All (Functional Pearl)" by Shen, Kashiwa, and Kuper [link](https://dl.acm.org/doi/abs/10.1145/3607849).
They use the `freer` from "Freer Monads, More Extensible Effects" by Kiselyov and Ishii.
Free monads "the" semantics for effect and handlers, so a translation is somewhat mechanical.

## Example

We implement the classic bookseller example, taken from HasChor:

```koka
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
```

It (and the handlers) contain print statements to trace the execution flow.
We can interpret the program in two ways: a single-threaded execution and an async-based local network model.
All handlers are translated from HasChor.
The single threaded example is `main` in `bookseller.kk`:
```koka
fun main()
  val res =
    with run-choreo
    bookseller("")
  println(res)
```
and produces the trace
```
bookseller()> (buyer, title) ~> seller
choreo> communication from buyer to seller: Warbreaker
bookseller()> seller getting price
choreo> started local computation at seller
bookseller()> seller calculating price
Unwrapped Warbreaker
choreo> ended local computation at seller
bookseller()> (seller, price) ~> buyer
choreo> communication from seller to buyer: 30
bookseller()> buyer making decision
choreo> started local computation at buyer
bookseller()> buyer calculating decision
Unwrapped 30
choreo> ended local computation at buyer
bookseller()> branching
choreo> branching based on buyer with value True
bookseller()> decision is: True
bookseller()> seller getting date
choreo> started local computation at seller
bookseller()> buyer calculating date
Unwrapped Warbreaker
choreo> ended local computation at seller
bookseller()> (seller, date) ~> buyer
choreo> communication from seller to buyer: 91
choreo> finished branching based on buyer
Just(Wrap(unwrap: 91))
```
The async-based local network model is `main-async` in `bookseller.kk`:
```koka
fun main-async()
  val participants = [buyer.name, seller.name]
  val net = new-local-network(participants)
  val project = fn(name) fn() {
    with run-network-local(net, name)
    with epp(name)
    bookseller(name)
  }
  println("Started running")
  val res = list/interleavedx(participants.map(project)).map(exn/maybe)
  println("Results are:")
  println(res)
```
and produces
```
Started running
bookseller(buyer)> (buyer, title) ~> seller
epp(buyer)> communication from buyer to seller
epp(buyer)> sending message
network(buyer)> sending message Warbreaker to seller
bookseller(buyer)> seller getting price
epp(buyer)> local computation for seller
epp(buyer)> skipping computation
bookseller(buyer)> (seller, price) ~> buyer
epp(buyer)> communication from seller to buyer
epp(buyer)> receiving message
network(buyer)> receiving message from seller
bookseller(seller)> (buyer, title) ~> seller
epp(seller)> communication from buyer to seller
epp(seller)> receiving message
network(seller)> receiving message from buyer
network(seller)> got message Warbreaker
bookseller(seller)> seller getting price
epp(seller)> local computation for seller
epp(seller)> running computation
network(seller)> running computation
bookseller(seller)> seller calculating price
network(seller)> finished computation
epp(seller)> finished computation with 30
bookseller(seller)> (seller, price) ~> buyer
epp(seller)> communication from seller to buyer
epp(seller)> sending message
network(seller)> sending message 30 to buyer
bookseller(seller)> buyer making decision
epp(seller)> local computation for buyer
epp(seller)> skipping computation
bookseller(seller)> branching
epp(seller)> branching
epp(seller)> receiving from buyer
network(seller)> receiving message from buyer
network(buyer)> got message 30
bookseller(buyer)> buyer making decision
epp(buyer)> local computation for buyer
epp(buyer)> running computation
network(buyer)> running computation
bookseller(buyer)> buyer calculating decision
network(buyer)> finished computation
epp(buyer)> finished computation with True
bookseller(buyer)> branching
epp(buyer)> branching
epp(buyer)> broadcasting
network(buyer)> broadcasting message True
network(buyer)> sending message True to buyer
network(buyer)> sending message True to seller
network(buyer)> finished broadcasting message
epp(buyer)> finished broadcasting
epp(buyer)> starting computation
bookseller(buyer)> decision is: True
bookseller(buyer)> seller getting date
epp(buyer)> local computation for seller
epp(buyer)> skipping computation
bookseller(buyer)> (seller, date) ~> buyer
epp(buyer)> communication from seller to buyer
epp(buyer)> receiving message
network(buyer)> receiving message from seller
network(seller)> got message True
epp(seller)> got True
epp(seller)> starting computation
bookseller(seller)> decision is: True
bookseller(seller)> seller getting date
epp(seller)> local computation for seller
epp(seller)> running computation
network(seller)> running computation
bookseller(seller)> buyer calculating date
network(seller)> finished computation
epp(seller)> finished computation with 91
bookseller(seller)> (seller, date) ~> buyer
epp(seller)> communication from seller to buyer
epp(seller)> sending message
network(seller)> sending message 91 to buyer
epp(seller)> finished computation
network(buyer)> got message 91
epp(buyer)> finished computation
Results are:
[Just(Just(Wrap(unwrap: 91))),Just(Just(Empty))]
```