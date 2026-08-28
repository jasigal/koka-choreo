module choreo

import map

// Framework

// We don't have type level strings, so cheat a bit.
// V is the kind of value types
pub type proxy<l::V>
  Proxy(name : string)

abstract type located<a::V,l::V>
  Wrap(unwrap : a, ?show : a -> string, ?read : string -> exn a)
  Empty

// Automatically generated.
// Shows a string representation of the `located` type.
pub fun located/show(this : located<a,b>) : e string
  match this
    Wrap(unwrap, ?show) -> "Wrap(unwrap: " ++ unwrap.?show ++ ")"
    Empty -> "Empty"

// Our choreography effect.
// Note that since `choreo` contains itself (`comp` in `cond`), it must be
// as a `div` effect and so the types of these operations are `<choreo<e>,div>`
// as opposed to `<choreo<e>>`.
pub div effect choreo<e::E>
  ctl locally(loc : proxy<l>, comp : (forall<b> located<b,l> -> <div|e> b) -> <div|e> a, ?show : a -> string, ?read : string -> exn a) : located<a,l>
  ctl comm(from : proxy<l1>, msg : located<a,l1>, to : proxy<l2>) : located<a,l2>
  ctl cond(loc : proxy<l>, value : located<a,l>, comp : a -> <choreo<e>,div|e> b) : b

pub fun wrap(x : a, ?show : a -> string, ?read : string -> exn a) : located<a,l>
  Wrap(x, ?show, ?read)

fun unwrap(x : located<a,l>) : exn a
  match x {
    Wrap(y) -> y
    Empty -> throw("Should never happen in a well-type choreography!")
  }

fun unwrap-console(x : located<a,l>) : <console,exn> a
  match x {
    Wrap(y, ?show) ->
      println("Unwrapped " ++ ?show(y))
      y
    Empty -> throw("Should never happen in a well-type choreography!")
  }

pub fun (~>)(from_and_msg, to)
  val (from, msg) = from_and_msg
  comm(from, msg, to)

// Single-threaded handler from section 5.3
pub fun run-choreo(choreo : () -> <choreo<<exn,console|e>>,div,exn,console|e> a) : <div,exn,console|e> a
  with handler
    ctl locally(loc, comp, ?show, ?read)
      println("Started local computation at " ++ loc.name)
      val res = wrap(comp(unwrap-console))
      println("Ended local computation at " ++ loc.name)
      resume(res)
    ctl comm(from, msg, to)
      val Wrap(x, ?show, ?read) = msg
      println("Sending from " ++ from.name ++ " to " ++ to.name ++ ": " ++ ?show(x))
      val res = wrap(x)
      resume(res)
    ctl cond(loc, value, comp)
      val res =
        with run-choreo
        val Wrap(v, ?show) = value
        println("Branching based on " ++ loc.name ++ " with value " ++ ?show(v))
        val res = comp(v)
        println("Finished branching based on " ++ loc.name)
        res
      resume(res)
  choreo()

// Network effect

pub effect network<e::E>
  ctl run(comp : () -> <div|e> a) : a
  ctl send(msg : a, loc : string, ?show : a -> string) : ()
  ctl recv(loc : string, ?read : string -> exn a) : a
  ctl broadcast(msg : a, ?show : a -> string) : ()

// Given a location `loc`, do the endpoint projection
pub fun epp(loc' : string, choreo : () -> <choreo<<exn|e>>,div,exn|e> a) : <network<<exn|e>>,div,exn|e> a
  with handler
    ctl locally(loc, comp, ?show, ?read)
      if loc.name == loc' then
        val res = run(fn() {
          wrap(comp(unwrap))
        })
        resume(res)
      else
        resume(Empty)
    ctl comm(from, msg, to)
      if from.name == loc' then
        val Wrap(msg', ?show) = msg
        send(msg', to.name)
        resume(Empty)
      else if to.name == loc' then
        val Wrap(_, ?show, ?read) = msg
        val res = wrap(recv(from.name))
        resume(res)
      else
        resume(Empty)
    ctl cond(loc, value, comp)
      if loc.name == loc' then
        val res =
          val Wrap(value', ?show) = value
          broadcast(value')
          with epp(loc')
          comp(unwrap(value))
        resume(res)
      else
        val res =
          val Wrap(_, _, ?read) = value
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