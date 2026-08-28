// MIT License
// 
// Copyright 2024, Koka-Community Authors
// 
// Koka-Community libraries are free software; You can redistribute it and/or modify it under the terms of this license. 
// This repository is different than most Koka-Community libraries as it is intended to be eventually contributed to the main koka repository. 
// The files licensed under MIT are therefore freely available to be used in Koka and changed to the Apache 2 license.
// 
// Some of this is licensed under Apache 2
// 
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the “Software”), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
// 
// The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
// 
// THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

// Used for external interfaces
module std/async/null

// Abstract type used for passing `null` values to external functions
pub type null<a>

// Unsafe: transform any type to a `null` type; used internally by the compiler.
pub extern @null-any(x : a) : null<a>
  c  inline "(kk_box_is_null(#1) ? kk_datatype_null() : kk_datatype_unbox(#1))"
  cs inline "#1"
  js inline "(#1==null ? null : #1)"  // undefined -> null

// Transform a `:maybe` type to a `:null` type (using `null` for `Nothing`).
pub extern maybe/null(x : maybe<a>) : null<a>
  c  inline "(kk_std_core_types__is_Nothing(#1,kk_context()) ? kk_datatype_null() : kk_datatype_unbox((#1)._cons.Just.value) /* kk_datatype_unbox(kk_datatype_unjust(#1,kk_context())) */ )"
  cs inline "(#1.tag_ == __std_core._maybe_Tag.Nothing ? default(##1) : #1.@value)"
  js inline "(#1==null ? null : #1.value)"

// Transform a `:null` type to a `:maybe` type. Note that it is not
// always the case that `id(x) == maybe(null(x))` (e.g. when `x = Just(Nothing)`).
pub extern null/maybe( n : null<a> ) : maybe<a>
  c  inline "(kk_datatype_is_null(#1) ? kk_std_core_types__new_Nothing(kk_context()) : kk_std_core_types__new_Just(kk_datatype_box(#1),kk_context()))"
  cs inline "(EqualityComparer<##1>.Default.Equals(#1,default(##1)) ? __std_core._maybe<##1>.Nothing_ : new __std_core._maybe<##1>(#1))"
  js inline "(#1==null ? $std_core_types.Nothing : $std_core_types.Just(#1))"

// Cast a integer that is zero to a null
pub fun int/null( i : int ) : null<int>
    i.maybe.null

// Cast an empty string a null
pub fun string/null( s : string ) : null<string>
    s.maybe.null

// Cast a boolean `False` to null
pub fun bool/null( b : bool ) : null<()>
    if b then Just(()).null else Nothing.null

// val null-const : forall<a> null<a> = null(Nothing)
