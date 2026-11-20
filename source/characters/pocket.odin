#+feature dynamic-literals
#+vet !unused !using-stmt
package characters

import gk "../game_kernel"
@(require) import "core:log"
import psy "../physics"
import vmem "core:mem/virtual"
import  tools "../helpers"


// Throw Cloak
// on negative edge you teleport to the cloke 
pocket_add_cloak :: proc(char: ^gk.CharecterBase(Charecter)) {
    
}

pocket_pattern_cloak ::  proc(char: ^gk.CharecterBase(Charecter),index:int) {
   	pattern := tools.number_notation_to_pattern(
	    "236]l[",
	    index,
	    2,
	    true,
	    false,
		vmem.arena_allocator(&char.arena),
	)
}