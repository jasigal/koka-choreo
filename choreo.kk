module choreo

import map
import std/async/async

// Framework

pub type serializer<a>
  Serializer(enc : a -> string, dec : string -> exn a)

// We don't have type level strings, so cheat a bit.
// V is the kind of value types
pub type proxy<l::V>
  Proxy(name : string)

abstract type located<a::V,l::V>
  Wrap(unwrap : a, ?serializer : serializer<a>)
  Empty(?serializer : serializer<a>)

pub fun located/show(this : located<a,l>) : e string
  match this
    Wrap(unwrap, ?serializer) -> "Wrap(unwrap: " ++ (?serializer.enc)(unwrap) ++ ")"
    Empty -> "Empty"

// Our choreography effect.
// Note that since `choreo` contains itself (`comp` in `cond`), it must be
// as a `div` effect and so the types of these operations are `<choreo<e>,div>`
// as opposed to `<choreo<e>>`.
pub div effect choreo<e::E>
  ctl locally(loc : proxy<l>, comp : (forall<b> located<b,l> -> <div|e> b) -> <div|e> a, ?serializer : serializer<a>) : located<a,l>
  ctl comm(from : proxy<l1>, msg : located<a,l1>, to : proxy<l2>) : located<a,l2>
  ctl cond(loc : proxy<l>, value : located<a,l>, comp : a -> <choreo<e>,div|e> b) : b

pub fun wrap(x : a, ?serializer : serializer<a>) : located<a,l>
  Wrap(x, ?serializer)

fun unwrap(x : located<a,l>) : exn a
  match x {
    Wrap(y) -> y
    Empty -> throw("Should never happen in a well-type choreography!")
  }

fun unwrap-console(x : located<a,l>) : <console,exn> a
  match x {
    Wrap(y, ?serializer) ->
      println("Unwrapped " ++ (?serializer.enc)(y))
      y
    Empty -> throw("Should never happen in a well-type choreography!")
  }

pub fun (~>)(from_and_msg, to)
  val (from, msg) = from_and_msg
  comm(from, msg, to)

// Single-threaded handler from section 5.3
pub fun run-choreo(choreo : () -> <choreo<<exn,console|e>>,div,exn,console|e> a) : <div,exn,console|e> a
  with handler
    ctl locally(loc, comp, ?serializer)
      println("choreo> started local computation at " ++ loc.name)
      val res = wrap(comp(unwrap-console))
      println("choreo> ended local computation at " ++ loc.name)
      resume(res)
    ctl comm(from, msg, to)
      val Wrap(x, ?serializer) = msg
      println("choreo> communication from " ++ from.name ++ " to " ++ to.name ++ ": " ++ (?serializer.enc)(x))
      val res = wrap(x)
      resume(res)
    ctl cond(loc, value, comp)
      val res =
        with run-choreo
        val Wrap(v, ?serializer) = value
        println("choreo> branching based on " ++ loc.name ++ " with value " ++ (?serializer.enc)(v))
        val res = comp(v)
        println("choreo> finished branching based on " ++ loc.name)
        res
      resume(res)
  choreo()

// Network effect

alias location = string

pub effect network<e::E>
  ctl run(comp : () -> <div|e> a) : a
  ctl send(msg : a, loc : location, ?serializer : serializer<a>) : ()
  ctl recv(loc : location, ?serializer : serializer<a>) : a
  ctl broadcast(msg : a, ?serializer : serializer<a>) : ()

// Given a location `loc`, do the endpoint projection
pub fun epp(loc' : string, choreo : () -> <choreo<<exn,console|e>>,div,exn,console|e> a) : <network<<exn,console|e>>,div,exn,console|e> a
  val tag = "\x1b[1;32mepp(" ++ loc' ++ ")>\x1b[0m "
  with handler
    ctl locally(loc, comp, ?serializer)
      println(tag ++ "local computation for " ++ loc.name)
      if loc.name == loc' then
        println(tag ++ "running computation")
        val res = run(fn() {
          wrap(comp(unwrap), ?serializer)
        })
        println(tag ++ "finished computation with " ++ (?serializer.enc)(unwrap(res)))
        resume(res)
      else
        println(tag ++ "skipping computation")
        resume(Empty(?serializer))
    ctl comm(from, msg, to)
      val ?serializer =
        match msg {
          Wrap(_, s) -> s
          Empty(s) -> s
        }
      println(tag ++ "communication from " ++ from.name ++ " to " ++ to.name)
      if from.name == loc' then
        println(tag ++ "sending message")
        val Wrap(msg') = msg
        send(msg', to.name)
        resume(Empty(?serializer))
      else if to.name == loc' then
        println(tag ++ "receiving message")
        val res = wrap(recv(from.name))
        resume(res)
      else
        println(tag ++ "doing nothing")
        resume(Empty(?serializer))
    ctl cond(loc, value, comp)
      val ?serializer =
        match value {
          Wrap(_, s) -> s
          Empty(s) -> s
        }
      println(tag ++ "branching")
      if loc.name == loc' then
        val res =
          val Wrap(value') = value
          println(tag ++ "broadcasting")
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
          println(tag ++ "receiving from " ++ loc.name)
          val msg = recv(loc.name)
          println(tag ++ "got " ++ (?serializer.enc)(msg))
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
    ctl send(msg, loc, ?serializer)
      println(tag ++ "sending message " ++ (?serializer.enc)(msg) ++ " to " ++ loc)
      val channel = net.get(loc).get(self)
      emit(channel, (?serializer.enc)(msg))
      resume(())
    ctl recv(loc, ?serializer)
      println(tag ++ "receiving message from " ++ loc)
      val channel = net.get(self).get(loc)
      val msg = receive(channel)
      println(tag ++ "got message " ++ msg)
      resume((?serializer.dec)(msg))
    ctl broadcast(msg, ?serializer)
      println(tag ++ "broadcasting message " ++ (?serializer.enc)(msg))
      run-network-local(net, self, fn() {foreach(net.locations, fn(loc) {send(msg, loc)})})
      println(tag ++ "finished broadcasting message")
      resume(())
  with mask<async>
  with mask<ndet>
  comp()