package rollback
import gk "../game_kernel"
import "../utils"

RollbackState :: struct($CU:typeid) {
    world_state:gk.SerlizedWorld(CU),
    frame_number:int,
    inputs:[2]gk.Input,
    hash:u64 // some other type
}

MAX_ROLLBACK_FRAMES_STORED :: 20

RollbackMannager ::struct($CU:typeid) {
    state_buffer: utils.FrameTrackedBuffer(MAX_ROLLBACK_FRAMES_STORED,RollbackState(CU)),
    input_handler:input_handler,
    run_frame: proc(inputs:[2]gk.InputWithFrame,last_state:RollbackState(CU)) -> RollbackState
}


save_current_world_state :: proc(queue:^RollbackMannager($CU),world:gk.World(CU),frame:int) {
	serlized_state,hash := gk.serlize_world(g.world,allocator)
	state := RollbackState {
		world_state=serlized_state,
		frame_number=frame_number,
		hash=hash
	}
	utils.insert_at_frame(queue.buffer,state,frame)
}

load_world_state :: proc() {

}

// get local input
// handle_rollback
run_rollback_and_get_remote_input :: proc(rollback_manager:^RollbackMannager($CU),current_frame:int, local_input:gk.Input) -> (remote_input:gk.Input,new_state:RollbackState(CU)) {
    add_local_input(rollback_manager.input_handler,current_frame,local_input)
    incorect_frame := drain_remote_input_queue()
    rollback_count := current_frame-incorect_frame
    state := resimulate(rollback_manager,incorect_frame,rollback_count,current_frame)
    remote_input := get_remote_input(rollback_manager.input_handler)
    return remote_input,state
}

//goes back N frames and resimulates all of them
resimulate :: proc(rollback_manager:^RollbackMannager($CU),rollback_count:int,current_frame:int) -> RollbackState(CU){
    assert(current_frame > rollback_count,"you cant rollback into the future... yet")
    old_state := utils.get_at_frame(rollback_manager.state_buffer,current_frame - rollback_count)
    new_state := rollback_manager.run_frame(old_state.inputs,old_state)
    utils.insert_at_frame(new_state,currentframe - rollback_count)
    if rollback_count == 0 {
        // breaks the rollback
        // is this smart
        return utils.get_at_frame(rollback_manager.state_buffer,current_frame)
    }
    return resimulate(rollback_manager,rollback_count-1,current_frame)
    //
}
