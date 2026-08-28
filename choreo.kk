module choreo

import map
import std/async/async

// Framework

// We don't have type level strings, so cheat a bit.
// V is the kind of value types
pub type proxy<l::V>
  Proxy(name : string)

abstract type located<a::V,l::V>
  Wrap(unwrap : a, ?enc : a -> string, ?dec : string -> exn a)
  Empty(?enc : a -> string, ?dec : string -> exn a)

// Automatically generated.
// Shows a string representation of the `located` type.
pub fun located/show(this : located<a,b>) : e string
  match this
    Wrap(unwrap, ?enc) -> "Wrap(unwrap: " ++ unwrap.?enc ++ ")"
    Empty -> "Empty"

// Our choreography effect.
// Note that since `choreo` contains itself (`comp` in `cond`), it must be
// as a `div` effect and so the types of these operations are `<choreo<e>,div>`
// as opposed to `<choreo<e>>`.
pub div effect choreo<e::E>
  ctl locally(loc : proxy<l>, comp : (forall<b> located<b,l> -> <div|e> b) -> <div|e> a, ?enc : a -> string, ?dec : string -> exn a) : located<a,l>
  ctl comm(from : proxy<l1>, msg : located<a,l1>, to : proxy<l2>) : located<a,l2>
  ctl cond(loc : proxy<l>, value : located<a,l>, comp : a -> <choreo<e>,div|e> b) : b

pub fun wrap(x : a, ?enc : a -> string, ?dec : string -> exn a) : located<a,l>
  Wrap(x, ?enc, ?dec)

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
    ctl locally(loc, comp, ?enc, ?dec)
      println("choreo> started local computation at " ++ loc.name)
      val res = wrap(comp(unwrap-console))
      println("choreo> ended local computation at " ++ loc.name)
      resume(res)
    ctl comm(from, msg, to)
      val Wrap(x, ?enc, ?dec) = msg
      println("choreo> communication from " ++ from.name ++ " to " ++ to.name ++ ": " ++ ?enc(x))
      val res = wrap(x)
      resume(res)
    ctl cond(loc, value, comp)
      val res =
        with run-choreo
        val Wrap(v, ?enc) = value
        println("choreo> branching based on " ++ loc.name ++ " with value " ++ ?enc(v))
        val res = comp(v)
        println("choreo> finished branching based on " ++ loc.name)
        res
      resume(res)
  choreo()

// Network effect

alias location = string

pub effect network<e::E>
  ctl run(comp : () -> <div|e> a) : a
  ctl send(msg : a, loc : location, ?enc : a -> string) : ()
  ctl recv(loc : location, ?dec : string -> exn a) : a
  ctl broadcast(msg : a, ?enc : a -> string) : ()

// Given a location `loc`, do the endpoint projection
pub fun epp(loc' : string, choreo : () -> <choreo<<exn,console|e>>,div,exn,console|e> a) : <network<<exn,console|e>>,div,exn,console|e> a
  val tag = "\x1b[1;32mepp(" ++ loc' ++ ")>\x1b[0m "
  with handler
    ctl locally(loc, comp, ?enc, ?dec)
      println(tag ++ "local computation for " ++ loc.name)
      if loc.name == loc' then
        println(tag ++ "running computation")
        val res = run(fn() {
          wrap(comp(unwrap), ?enc, ?dec)
        })
        println(tag ++ "finished computation with " ++ ?enc(unwrap(res)))
        resume(res)
      else
        println(tag ++ "skipping computation")
        resume(Empty(?enc, ?dec))
    ctl comm(from, msg, to)
      val (?enc, ?dec) =
        match msg {
          Wrap(_, e, d) -> (e, d)
          Empty(e, d) -> (e, d)
        }
      println(tag ++ "communication from " ++ from.name ++ " to " ++ to.name)
      if from.name == loc' then
        println(tag ++ "sending message")
        val Wrap(msg') = msg
        send(msg', to.name)
        resume(Empty(?enc, ?dec))
      else if to.name == loc' then
        println(tag ++ "receiving message")
        val res = wrap(recv(from.name))
        resume(res)
      else
        println(tag ++ "doing nothing")
        resume(Empty(?enc, ?dec))
    ctl cond(loc, value, comp)
      println(tag ++ "branching")
      if loc.name == loc' then
        val res =
          val Wrap(value', ?enc) = value
          println(tag ++ "broadcasting " ++ ?enc(value'))
          broadcast(value')
          println(tag ++ "finished broadcasting")
          with epp(loc')
          println(tag ++ "starting computation")
          val res = comp(unwrap(value))
          println(tag ++ "finished computation")
          res
        resume(res)
      else
        val res =
          val Wrap(_, ?enc, ?dec) = value
          println(tag ++ "receiving from " ++ loc.name)
          val msg = recv(loc.name)
          println(tag ++ "got " ++ ?enc(msg))
          with epp(loc')
          println(tag ++ "starting computation")
          val res = comp(msg)
          println(tag ++ "finished computation")
          res
        resume(res)
  with mask<network>
  choreo()

alias content = string
alias message-buffer = map<location,channel<content>>
alias local-network = map<location,message-buffer>

fun new-empty-message-buffer(locs : list<location>) : async message-buffer
  make-map(string/(==), list/map(locs, fn(loc) {(loc, channel())}))

pub fun new-local-network(locs : list<location>) : async local-network
  make-map(string/(==), list/map(locs, fn(loc) {(loc, new-empty-message-buffer(locs))}))

fun locations(net : local-network) : list<location>
  net.keys

pub fun run-network-local(net : local-network, self : location, comp : () -> <network<<exn,console|e>>,div,exn,console|e> a) : <async,ndet,div,exn,console|e> a
  val tag = "\x1b[1;34mnetwork(" ++ self ++ ")>\x1b[0m "
  with handler
    ctl choreo/run(m)
      println(tag ++ "running computation")
      val res =
        with mask<async>
        with mask<ndet>
        m()
      println(tag ++ "finished computation")
      resume(res)
    ctl send(msg, loc, ?enc)
      println(tag ++ "sending message " ++ ?enc(msg) ++ " to " ++ loc)
      val channel = net.get(loc).get(self)
      emit(channel, ?enc(msg))
      resume(())
    ctl recv(loc, ?dec)
      println(tag ++ "receiving message from " ++ loc)
      val channel = net.get(self).get(loc)
      val msg = receive(channel)
      println(tag ++ "got message " ++ msg)
      resume(?dec(msg))
    ctl broadcast(msg, ?enc)
      println(tag ++ "broadcasting message " ++ ?enc(msg))
      run-network-local(net, self, fn() {foreach(net.locations, fn(loc) {send(msg, loc)})})
      println(tag ++ "finished broadcasting message")
      resume(())
  with mask<async>
  with mask<ndet>
  comp()

// Existential type using Rank-2 types
// Types which can be turned into a string
type dyn
  Dyn(get : forall<r,e> (forall<a> (a, a -> e string) -> e r) -> e r)

val test = Dyn(fn(f) {f(1, show)})

fun print-dyn(x : dyn) : <console> ()
  (x.get)(fn(y, showy) {print(showy(y))})