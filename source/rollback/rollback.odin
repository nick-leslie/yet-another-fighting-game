package rollback
import gk "../game_kernel"
import "../utils"

// we could make this more generic
RollbackState :: struct($CU:typeid) {
    world_state:gk.World(CU),
    frame_number:int,
    inputs:[2]gk.Input,
    hash:u64, // some other type
}

MAX_ROLLBACK_FRAMES_STORED :: 60*90 // todo refine this to the max seconds

MAX_REMOTE_INPUTS :: 40
RollbackMannager ::struct($CU:typeid) {
    state_buffer: [dynamic]RollbackState(CU),
    run_frame: proc(inputs:[2]gk.InputWithFrame,last_state:RollbackState(CU),frame:int) -> RollbackState(CU),
   	arena:     		vmem.Arena,
    input_buffers: [dynamic][2]Maybe(gk.InputWithFrame),
    remote_index:int,
    remote_input_queue:utils.RingBuffer(MAX_REMOTE_INPUTS,gk.InputWithFrame),
    local_index:int,
    current_frame: int,
}

make_rollback_mannager :: proc($CU:typeid,local_index:int,remote_index:int) -> RollbackMannager(CU) {
    rollback_mannager := RollbackMannager {
        local_index = local_index,
        remote_index=remote_index,
        current_frame=0,
    }
   	arena_alocator := vmem.arena_allocator(&rollback_mannager.arena)
    make_dynamic_array_len_cap(&rollback_mannager.state_buffer,0,MAX_ROLLBACK_FRAMES_STORED)
    make_dynamic_array_len_cap(&rollback_mannager.input_buffers,0,MAX_ROLLBACK_FRAMES_STORED)
}


save_current_world_state :: proc(rollback_manager:^RollbackMannager($CU),world:gk.World(CU),frame:int) {
	serlized_state,hash := gk.serlize_world(g.world,allocator)
	state := RollbackState {
		world_state=serlized_state,
		frame_number=frame_number,
		hash=hash,
	}
	rollback_manager.state_buffer[frame] = state
}



// get local input
// handle_rollback
run_rollback_and_get_remote_input :: proc(rollback_manager:^RollbackMannager($CU),current_frame:int, local_input:gk.Input) -> (remote_input:gk.Input,new_state:RollbackState(CU)) {
    add_local_input(rollback_manager.input_handler,current_frame,local_input)
    incorect_frame := drain_remote_input_queue_and_correct_buffer()
    state := resimulate(rollback_manager,incorect_frame,current_frame)
    remote_input := get_remote_input(rollback_manager.input_handler)
    return remote_input,state
}

//so the goal
// run rollback/get remote input
// run game
// increment frame counter

get_last_state :: proc(rollback_manager:RollbackMannager($CU)) -> RollbackState(CU){
    return rollback_manager.state_buffer[rollback_manager.current_frame-1]
}

save_new_state :: proc(rollback_manager:^RollbackMannager($CU),state:RollbackState(CU)) {
    rollback_manager.state_buffer[rollback_manager.current_frame] = state
    rollback_manager.current_frame += 1
}

//goes back N frames and resimulates all of them
resimulate :: proc(rollback_manager:^RollbackMannager($CU),current_resimulated_frame:int,target_frame:int) -> RollbackState(CU){
    // assert(target_frame < current_resimulated_frame,"you cant rollback into the future... yet")
    if current_resimulated_frame == target_frame-1 {
        // breaks the rollback
        // is this smart
        return rollback_manager.state_buffer[current_resimulated_frame]
    }
    old_state := utils.get_at_frame(rollback_manager.state_buffer,current_resimulated_frame)
    inputs := {
        rollback_manager.input_buffers[current_resimulated_frame][0],
        rollback_manager.input_buffers[current_resimulated_frame][1],
    }
    new_state := rollback_manager.run_frame(inputs,old_state,current_resimulated_frame)
   	rollback_manager.state_buffer[current_resimulated_frame] = new_state
    return resimulate(rollback_manager,current_resimulated_frame+1,target_frame)
    //
}


add_local_input :: proc(rm:^RollbackMannager,frame:int,input:gk.Input) {
    utils.insert_at_frame(&rm.input_buffers[rm.local_index],gk.InputWithFrame {
        frame,
        input,
    },frame)
}


// drain the remote input queue here
drain_remote_input_queue_and_correct_buffer :: proc (rm:^RollbackMannager) -> int {
    earlyest_mistake := max(int)
    for utils.ring_peek(rm.remote_input_queue) != nil {
        item,err := utils.ring_pop(&rm.remote_input_queue)
        if err != .None {
            assert(false,"this should be handled")
        }
        if item.frame < earlyest_mistake {
            earlyest_mistake = item.frame
        }
        rm.input_buffers[item.frame][rm.remote_index] = item
    }
    if earlyest_mistake == max(int) {
        return -1
    } 
    return earlyest_mistake
}

get_remote_input_or_predict :: proc(rm:^RollbackMannager,frame:int) -> gk.Input {
    if rm.input_buffers[frame][rm.remote_index] != nil {
        return rm.input_buffers[frame][rm.remote_index]
    }
    rm.input_buffers[frame][rm.remote_index] = rm.input_buffers[frame-1][rm.remote_index]
    return rm.input_buffers[frame][rm.remote_index]
}
