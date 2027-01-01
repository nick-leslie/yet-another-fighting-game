#+feature dynamic-literals
#+vet !unused !using-stmt
package characters

import gk "../game_kernel"
@(require) import "core:log"
import psy "../physics"
import vmem "core:mem/virtual"
import  tools "../helpers"
import "../utils"

Pocket :: struct {
    light_fireball_entity_index:int,
}


create_pocket_charecter :: proc(pos:[4]i16) -> gk.CharecterBase(Charecter) {
    hooks := gk.CharecterHooks(Charecter) {
        damage_formula = gk.make_default_dammage_formula(Charecter),
        charecter_check_counterhit = gk.make_default_counterhit_check(Charecter),
	}
    charecter := gk.CharecterBase(Charecter) {
  		health=200, // todo change me
		max_health=200,
		body = psy.body_init(pos),
		collision_box = psy.box_init({},{gk.CHARACTER_CAPSULE_RADIUS*2,0, gk.CHARACTER_CAPSULE_HALF_HEIGHT * 2,0}),
		move_speed = psy.init_from_parts(7,0),
		air_move_speed = psy.init_from_parts(10,0),
		jump_height = psy.init_from_parts(15,0),
		grav = psy.init_from_parts(1,5),
		p1_side = true,
		hooks = hooks,
		charecter_info=Charecter {
			budget=0,
			charecter_spesific_data = Pocket {
			},
		},
    }
   	gk.initilize_charecter_memory(&charecter)
	add_pocket_states(&charecter)
	return charecter
}


add_pocket_states:: proc(charecter:^gk.CharecterBase(Charecter)) {
    air_state_cancel_index = gk.push_function(&charecter.hooks.moveCheckExit,air_state_cancel)
    cancelable_on_hit_or_block_index = gk.push_function(&charecter.hooks.moveCheckExit,cancelable_on_hit_or_block)
   	nutral_on_frame_index = gk.push_function(&charecter.hooks.onFrame,proc(char: ^gk.CharecterBase(Charecter),w:^gk.World(Charecter)) {
		//todo if should we check if grounded?
		// we are going to have to change this

		if char.in_air == false {
		    char.body.velocity.x = psy.Fixed12_4 {}
		}
	})
   	add_universal_states(charecter)
	cyberpunk_add_state_movement(charecter) // the nill is tmp
	pocket_add_cloak(charecter)
}


// Throw Cloak
// on negative edge you teleport to the cloke
pocket_add_cloak :: proc(char: ^gk.CharecterBase(Charecter)) {
    light_cloak_entity_index := pocket_entity_cloak_light(char)

}

pocket_pattern_cloak ::  proc(char: ^gk.CharecterBase(Charecter),index:int) {
   	pattern := tools.number_notation_to_pattern(
	    "236l",
	    index,
	    2,
	    true,
	    false,
		vmem.arena_allocator(&char.arena),
	)
	append(&char.patterns, pattern)
}

pocket_state_light_cloak :: proc(char: ^gk.CharecterBase(Charecter)) -> int {
    hurt_box := gk.Hurt_box {
        box = psy.box_init([4]i16{0,0,0, 0},[4]i16{5,0, 10,0}),
    }
    spawn_fireball_on_frame_index := gk.push_function(&char.hooks.onFrame,proc(char: ^gk.CharecterBase(Charecter),w:^gk.World(Charecter)) {
  		log.debug("spawn fireball")
        cyber:= &char.serlized_state.charecter_info.charecter_spesific_data.(Pocket)
        gk.activate_entity(char,cyber.light_fireball_entity_index,w) // activate fireball
   	})
    move := gk.State {
        name="light cloak",
        moveboxs = {hurt_box},
        damage = 0,
        air_ok = true,
        frames = {

        },
  		isAttack  = true,
		hitstun   = 15,
		blockstun = 10,
    }
    // add startup
    for i:= 0;i<5;i+=1 {
        append(&move.frames,gk.Frame {
    		frame_type = gk.FrameType.Startup,
    		//
    		hurtbox_list = {0},
    		hitbox_list = {},
    		 // todo change me
		})
    }
    append(&move.frames,gk.Frame {
		frame_type = gk.FrameType.Active,
		//
		hurtbox_list = {0},
		hitbox_list = {},
		on_frame =  spawn_fireball_on_frame_index,
		 // todo change me
	})
    for i:= 0;i<14;i+=1 {
        append(&move.frames,gk.Frame {
    		frame_type = gk.FrameType.Recovery,
    		//
    		hurtbox_list = {0},
    		hitbox_list = {},
    		 // todo change me
		})
    }
    append(&move.frames,gk.Frame {
		frame_type = gk.FrameType.Recovery,
		//
		hurtbox_list = {0},
		hitbox_list = {},
		 // todo change me
		check_exit = air_state_cancel_index, // todo change me
	})

   	append(&char.states, move)
	index := len(char.states)-1
	return index
}


pocket_entity_cloak_light ::proc(char: ^gk.CharecterBase($Charecter)) -> int{
   	context.allocator = vmem.arena_allocator(&char.arena)
    on_frame_index := gk.push_function(&char.hooks.onFrame,proc(charecter: ^gk.CharecterBase(Charecter),w:^gk.World(Charecter)) {
        entity_index := charecter.serlized_state.charecter_info.charecter_spesific_data.(Cyberpunk).light_fireball_entity_index
        entity := &charecter.entity_pool.buffer[entity_index]
		if entity.charecter_ptr.p1_side do entity.body.velocity.x = psy.invert_fixed(entity.move_speed)
		if !entity.charecter_ptr.p1_side do entity.body.velocity.x = entity.move_speed
	})
	utils.ring_push(&char.entity_pool,gk.Entity(Charecter) {
		move_speed = psy.init_from_parts(4,0),
		states = {
			gk.State {
				damage = 10,
				hitstun = 16,
				blockstun = 32,
				hitstop = 10,
				moveboxs = {
					gk.Hit_box {
					    box = psy.box_init(
							[4]i16{0,0,0, 0},
							[4]i16{10,0,5,0},
						),
						hitKnockback = psy.vec2_init({1,0,0, 0}),
						blockPushback = psy.vec2_init({5,0,0,0}),
					},
					gk.Hurt_box {
					    box = psy.box_init([4]i16{0,0,0,0},[4]i16{5,0, 5,0}),
					},
				},
				frames= {
					gk.Frame {
						frame_type = gk.FrameType.Recovery,
						//
						hurtbox_list = {
							1,
						},
						hitbox_list= {0},
						on_frame = on_frame_index,
						 // todo change me
					},
				},
			},
		},
		activate=  proc(self:^gk.Entity(Charecter),charecter:^gk.CharecterBase(Charecter),world:^gk.World(Charecter)){
			self.body.position = charecter.body.position
		}, // this runs onetime
		update=            proc(self:^gk.Entity(Charecter),charecter:^gk.CharecterBase(Charecter),world:^gk.World(Charecter)){},
		on_hit=			   proc(self:^gk.Entity(Charecter),hit_ctx:gk.CheckHitResult,w:^gk.World(Charecter)){
			gk.deactivate_entity(self,self.charecter_ptr,w)
		},
		on_block=		   proc(self:^gk.Entity(Charecter),hit_ctx:gk.CheckHitResult,w:^gk.World(Charecter)){
			gk.deactivate_entity(self,self.charecter_ptr,w)
		},
		physcis_update=    proc(self:^gk.Entity(Charecter),charecter:^gk.CharecterBase(Charecter),world:^gk.World(Charecter)){},
		deactivate=        proc(self:^gk.Entity(Charecter),charecter:^gk.CharecterBase(Charecter),world:^gk.World(Charecter)) {},
	})
	log.debug(char.entity_pool)
	index := char.entity_pool.index-1
	return index
}
