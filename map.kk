module map

pub type map<k,v>
  Map(eq : (k, k) -> bool, get-list : list<(k,v)>)

pub fun show-map(m : map<k,v>, show-k : k -> string, show-v : v -> string) : string {
  "{" ++ m.get-list.map(fn(p) {show-k(p.fst) ++ " -> " ++ show-v(p.snd)}).join(", ") ++ "}"
}

pub fun show(m : map<int,int>) : string {
  show-map(m, show, show)
}

fun nub-by(xs : list<x>, eq : (x, x) -> bool) : list<x> {
  xs.foldr(Nil, fn(cur, acc) {Cons(cur, acc.filter(fn(x) {!eq(x,cur)}))})
}

pub fun make-map(eq : (k, k) -> bool, xs : list<(k,v)>) : map<k,v> {
  Map(eq, xs.nub-by(fn(p,q) {eq(p.fst,q.fst)}))
}

pub fun lookup(m : map<k,v>, k : k) : maybe<v> {
  m.get-list.lookup(fn(k') {eq(m)(k',k)})
}

pub fun get(m : map<k,v>, k : k) : exn v {
  match m.lookup(k) {
    Just(v) -> v
    Nothing -> throw("map.get: key not found")
  }
}

pub fun remove(m : map<k,v>, ks : list<k>) : map<k,v> {
  Map(m.eq, m.get-list.remove(fn(p) {ks.any(fn(k) {eq(m)(k,p.fst)})}))
}

pub fun restrict(m : map<k,v>, ks : list<k>) : map<k,v> {
  Map(m.eq, m.get-list.filter(fn(p) {ks.any(fn(k) {eq(m)(k,p.fst)})}))
}

pub fun update(m : map<k,v>, k : k, v : v) : map<k,v> {
  Map(m.eq, Cons((k,v), m.get-list.remove(fn(p) {eq(m)(p.fst,k)})))
}

pub fun keys(m : map<k,v>) : list<k>
  m.get-list.map(fst)